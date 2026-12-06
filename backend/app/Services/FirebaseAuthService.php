<?php

namespace App\Services;

use Firebase\JWT\JWT;
use Firebase\JWT\Key;
use Google\Auth\Credentials\ServiceAccountCredentials;
use Illuminate\Http\Client\PendingRequest;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;

class FirebaseAuthService
{
    private const GOOGLE_SECURETOKEN_CERTS_URL =
        'https://www.googleapis.com/robot/v1/metadata/x509/securetoken@system.gserviceaccount.com';

    private const CERTS_CACHE_KEY = 'firebase_securetoken_x509_certs';

    private string $projectId;
    private ?string $credentialsPath;

    public function __construct()
    {
        $configuredPath = config('services.firebase.credentials');
        $defaultPath = storage_path('firebase/ibusehat-7905b-firebase-adminsdk-fbsvc-9656275e49.json');

        $resolvedPath = null;
        if (is_string($configuredPath) && $configuredPath !== '') {
            $candidate = is_file($configuredPath)
                ? $configuredPath
                : base_path($configuredPath);
            if (is_file($candidate)) {
                $resolvedPath = $candidate;
            }
        } elseif (is_file($defaultPath)) {
            $resolvedPath = $defaultPath;
        }

        $this->credentialsPath = $resolvedPath;

        $projectId = config('services.firebase.project_id');
        if ((!is_string($projectId) || $projectId === '') && $this->credentialsPath !== null) {
            $json = json_decode((string) file_get_contents($this->credentialsPath), true);
            if (is_array($json) && !empty($json['project_id'])) {
                $projectId = (string) $json['project_id'];
            }
        }

        $this->projectId = (is_string($projectId) && $projectId !== '')
            ? $projectId
            : 'ibusehat-7905b';
    }

    /**
     * Verifikasi Firebase ID Token secara kriptografis (RS256) menggunakan
     * sertifikat publik Google SecureToken dan sinkronisasi opsional via
     * Firebase Admin Identity Toolkit API (Service Account).
     *
     * @return array{
     *   uid: string,
     *   email: string,
     *   email_verified: bool,
     *   name: ?string,
     *   picture: ?string,
     *   google_id: ?string
     * }|null
     */
    public function verifyIdToken(string $idToken): ?array
    {
        $parts = explode('.', $idToken);
        if (count($parts) !== 3) {
            Log::warning('Firebase ID token format invalid (not 3 JWT segments)');
            return null;
        }

        $headerJson = JWT::urlsafeB64Decode($parts[0]);
        $header = json_decode($headerJson, true);
        if (!is_array($header)) {
            Log::warning('Firebase ID token header cannot be decoded');
            return null;
        }

        $alg = $header['alg'] ?? null;
        $kid = $header['kid'] ?? null;

        if ($alg !== 'RS256' || !is_string($kid) || $kid === '') {
            Log::warning('Firebase ID token invalid alg or missing kid', [
                'alg' => $alg,
                'kid' => $kid,
            ]);
            return null;
        }

        $certs = $this->getPublicCertificates();
        if (!isset($certs[$kid])) {
            // Kemungkinan rotasi kunci Google: paksa refresh sekali
            $certs = $this->getPublicCertificates(forceRefresh: true);
        }

        if (!isset($certs[$kid])) {
            Log::warning('Firebase ID token kid not found in Google SecureToken certificates', [
                'kid' => $kid,
            ]);
            return null;
        }

        try {
            $previousLeeway = JWT::$leeway;
            JWT::$leeway = 60;
            try {
                $decodedObj = JWT::decode($idToken, new Key($certs[$kid], 'RS256'));
            } finally {
                JWT::$leeway = $previousLeeway;
            }
        } catch (\Throwable $e) {
            Log::warning('Firebase ID token signature/expiry verification failed', [
                'error' => $e->getMessage(),
            ]);
            return null;
        }

        $payload = json_decode((string) json_encode($decodedObj), true);
        if (!is_array($payload)) {
            return null;
        }

        $expectedIssuer = "https://securetoken.google.com/{$this->projectId}";
        $iss = $payload['iss'] ?? null;
        $aud = $payload['aud'] ?? null;
        $sub = $payload['sub'] ?? null;
        $authTime = $payload['auth_time'] ?? null;

        if ($iss !== $expectedIssuer) {
            Log::warning('Firebase ID token issuer mismatch', [
                'expected' => $expectedIssuer,
                'actual'   => $iss,
            ]);
            return null;
        }

        if ($aud !== $this->projectId) {
            Log::warning('Firebase ID token audience mismatch', [
                'expected' => $this->projectId,
                'actual'   => $aud,
            ]);
            return null;
        }

        if (!is_string($sub) || trim($sub) === '' || strlen($sub) > 128) {
            Log::warning('Firebase ID token invalid sub (Firebase UID)');
            return null;
        }

        if ($authTime !== null && (int) $authTime > (time() + 60)) {
            Log::warning('Firebase ID token auth_time is in the future');
            return null;
        }

        $email = isset($payload['email']) ? trim((string) $payload['email']) : '';
        $emailVerified = (bool) ($payload['email_verified'] ?? false);
        $name = isset($payload['name']) ? trim((string) $payload['name']) : null;
        $picture = isset($payload['picture']) ? trim((string) $payload['picture']) : null;

        $googleId = null;
        $identities = $payload['firebase']['identities'] ?? null;
        if (is_array($identities) && !empty($identities['google.com'][0])) {
            $googleId = (string) $identities['google.com'][0];
        }

        // Jika Service Account tersedia dan email kosong atau check_revoked aktif,
        // ambil & validasi langsung dari Firebase Admin Identity Toolkit API.
        $checkRevoked = (bool) config('services.firebase.check_revoked', false);
        if ($this->credentialsPath !== null && ($email === '' || $checkRevoked)) {
            $adminUser = $this->lookupUserFromAdminApi($sub);
            if ($adminUser === null && $checkRevoked) {
                return null;
            }
            if (is_array($adminUser)) {
                if (!empty($adminUser['disabled'])) {
                    Log::warning('Firebase user account is disabled', ['uid' => $sub]);
                    return null;
                }
                if (
                    $checkRevoked &&
                    !empty($adminUser['validSince']) &&
                    isset($payload['iat']) &&
                    (int) $payload['iat'] < (int) $adminUser['validSince']
                ) {
                    Log::warning('Firebase ID token has been revoked', ['uid' => $sub]);
                    return null;
                }
                if ($email === '' && !empty($adminUser['email'])) {
                    $email = trim((string) $adminUser['email']);
                    $emailVerified = (bool) ($adminUser['emailVerified'] ?? $emailVerified);
                }
                if (($name === null || $name === '') && !empty($adminUser['displayName'])) {
                    $name = trim((string) $adminUser['displayName']);
                }
                if (($picture === null || $picture === '') && !empty($adminUser['photoUrl'])) {
                    $picture = trim((string) $adminUser['photoUrl']);
                }
                if ($googleId === null && !empty($adminUser['providerUserInfo']) && is_array($adminUser['providerUserInfo'])) {
                    foreach ($adminUser['providerUserInfo'] as $provider) {
                        if (($provider['providerId'] ?? null) === 'google.com' && !empty($provider['rawId'])) {
                            $googleId = (string) $provider['rawId'];
                            break;
                        }
                    }
                }
            }
        }

        if ($email === '') {
            Log::warning('Firebase ID token missing email claim', ['uid' => $sub]);
            return null;
        }

        if (isset($payload['email_verified']) && !$emailVerified) {
            Log::warning('Firebase ID token email is not verified', [
                'uid'   => $sub,
                'email' => $email,
            ]);
            return null;
        }

        return [
            'uid'            => $sub,
            'email'          => $email,
            'email_verified' => $emailVerified,
            'name'           => ($name !== '') ? $name : null,
            'picture'        => ($picture !== '') ? $picture : null,
            'google_id'      => $googleId,
        ];
    }

    /**
     * Ambil sertifikat publik X.509 Google SecureToken dengan caching.
     *
     * @return array<string, string>
     */
    private function getPublicCertificates(bool $forceRefresh = false): array
    {
        if (!$forceRefresh) {
            $cached = Cache::get(self::CERTS_CACHE_KEY);
            if (is_array($cached) && !empty($cached)) {
                return $cached;
            }
        }

        try {
            $response = $this->httpClient()
                ->timeout(10)
                ->get(self::GOOGLE_SECURETOKEN_CERTS_URL);

            if (!$response->successful()) {
                Log::error('Failed to fetch Google SecureToken public certificates', [
                    'status' => $response->status(),
                ]);
                return [];
            }

            $certs = $response->json();
            if (!is_array($certs) || empty($certs)) {
                return [];
            }

            $ttlSeconds = 3600;
            $cacheControl = $response->header('Cache-Control');
            if (is_string($cacheControl) && preg_match('/max-age=(\d+)/i', $cacheControl, $matches)) {
                $ttlSeconds = max(300, (int) $matches[1]);
            }

            Cache::put(self::CERTS_CACHE_KEY, $certs, now()->addSeconds($ttlSeconds));

            return $certs;
        } catch (\Throwable $e) {
            Log::error('Error fetching Google SecureToken public certificates', [
                'error' => $e->getMessage(),
            ]);
            return [];
        }
    }

    /**
     * Lookup data user langsung ke Firebase Admin Identity Toolkit menggunakan
     * Service Account JSON (hanya di backend).
     */
    private function lookupUserFromAdminApi(string $uid): ?array
    {
        if ($this->credentialsPath === null || !is_file($this->credentialsPath)) {
            return null;
        }

        try {
            $scopes = ['https://www.googleapis.com/auth/identitytoolkit'];
            $credentials = new ServiceAccountCredentials($scopes, $this->credentialsPath);
            $tokenData = $credentials->fetchAuthToken();
            $accessToken = $tokenData['access_token'] ?? null;

            if (!is_string($accessToken) || $accessToken === '') {
                return null;
            }

            $url = "https://identitytoolkit.googleapis.com/v1/projects/{$this->projectId}/accounts:lookup";
            $response = $this->httpClient()
                ->withToken($accessToken)
                ->timeout(10)
                ->post($url, [
                    'localId' => [$uid],
                ]);

            if (!$response->successful()) {
                Log::warning('Firebase Admin Identity Toolkit lookup failed', [
                    'status' => $response->status(),
                ]);
                return null;
            }

            $users = $response->json('users');
            if (is_array($users) && isset($users[0]) && is_array($users[0])) {
                return $users[0];
            }
        } catch (\Throwable $e) {
            Log::warning('Firebase Admin Identity Toolkit lookup exception', [
                'error' => $e->getMessage(),
            ]);
        }

        return null;
    }

    private function httpClient(): PendingRequest
    {
        $caBundle = config('services.http.ca_bundle');
        if (is_string($caBundle) && $caBundle !== '' && is_file($caBundle)) {
            return Http::withOptions(['verify' => $caBundle]);
        }

        return Http::withOptions([]);
    }
}
