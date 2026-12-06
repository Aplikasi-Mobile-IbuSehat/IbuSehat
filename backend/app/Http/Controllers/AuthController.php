<?php

// app/Http/Controllers/AuthController.php

namespace App\Http\Controllers;

use App\Models\User;
use App\Services\FirebaseAuthService;
use Illuminate\Http\Request;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Str;

class AuthController extends Controller
{
    private static ?bool $hasFirebaseUidColumn = null;

    // -------------------------------------------------------------------------
    // Public endpoints
    // -------------------------------------------------------------------------

    /**
     * Endpoint utama autentikasi: menerima Firebase ID Token dari Flutter,
     * memverifikasinya lewat FirebaseAuthService, mencari/membuat user MySQL,
     * dan mengembalikan Laravel Sanctum API Token.
     */
    public function firebaseLogin(Request $request, FirebaseAuthService $firebaseAuth): JsonResponse
    {
        $request->validate([
            'id_token' => 'required|string',
        ]);

        try {
            $firebaseUser = $firebaseAuth->verifyIdToken($request->string('id_token')->toString());

            if (!$firebaseUser) {
                return response()->json(['message' => 'Token tidak valid'], 401);
            }

            $user = $this->findOrCreateUser($firebaseUser);

            $user->tokens()->delete();

            $token = $user->createToken('firebase-auth')->plainTextToken;

            return response()->json([
                'token' => $token,
                'user'  => $this->formatUser($user),
            ]);
        } catch (\Throwable $e) {
            Log::error('Firebase login failed', [
                'error' => $e->getMessage(),
                'trace' => $e->getTraceAsString(),
            ]);

            return response()->json(['message' => 'Login gagal, coba lagi nanti'], 500);
        }
    }

    /**
     * Alias kompatibilitas untuk route lama POST /api/auth/google.
     */
    public function googleLogin(Request $request, FirebaseAuthService $firebaseAuth): JsonResponse
    {
        return $this->firebaseLogin($request, $firebaseAuth);
    }

    public function logout(Request $request): JsonResponse
    {
        $request->user()->currentAccessToken()?->delete();

        return response()->json(['message' => 'Berhasil keluar']);
    }

    public function updateOnboarding(Request $request): JsonResponse
    {
        $user = $request->user();

        $validated = $request->validate([
            'height'        => ['sometimes', 'nullable', 'numeric', 'min:100', 'max:220'],
            'weight'        => ['sometimes', 'nullable', 'numeric', 'min:30', 'max:200'],
            'target_weight' => ['sometimes', 'nullable', 'numeric', 'min:30', 'max:200'],
            'age'           => ['sometimes', 'nullable', 'integer', 'min:12', 'max:80'],
            'delivery_date' => ['sometimes', 'nullable', 'date'],
        ]);

        $user->fill($validated);
        $user->is_onboarding_done = true;
        $user->save();

        return response()->json([
            'message'              => 'Onboarding status updated',
            'is_onboarding_done'   => true,
            'health_data_complete' => $user->hasCompleteHealthData(),
        ]);
    }

    public function getUser(Request $request): JsonResponse
    {
        return response()->json($this->formatUser($request->user()));
    }

    // -------------------------------------------------------------------------
    // Private helpers
    // -------------------------------------------------------------------------

    private function findOrCreateUser(array $firebaseUser): User
    {
        $firebaseUid = $firebaseUser['uid'];
        $email = $firebaseUser['email'];
        $googleId = $firebaseUser['google_id'] ?? null;
        $hasFirebaseCol = $this->supportsFirebaseUidColumn();

        $fallbackName = Str::of($email)
            ->before('@')
            ->replace(['.', '_', '-'], ' ')
            ->title()
            ->toString();

        $name = !empty($firebaseUser['name'])
            ? $firebaseUser['name']
            : ($fallbackName ?: 'User');

        // 1. Cari berdasarkan firebase_uid terlebih dahulu
        $user = null;
        if ($hasFirebaseCol) {
            $user = User::where('firebase_uid', $firebaseUid)->first();
        }

        // 2. Fallback: cari berdasarkan google_id lama agar akun tidak duplikat
        if (!$user && !empty($googleId)) {
            $user = User::where('google_id', $googleId)->first();
        }

        // 3. Fallback: cari berdasarkan email akun lama
        if (!$user) {
            $user = User::where('email', $email)->first();
        }

        if ($user) {
            $user->name = $name;
            if (!empty($firebaseUser['picture'])) {
                $user->avatar = $firebaseUser['picture'];
            }
            if ($hasFirebaseCol) {
                $user->firebase_uid = $firebaseUid;
            }
            if (!empty($googleId)) {
                $user->google_id = $googleId;
            } elseif (empty($user->google_id)) {
                $user->google_id = $firebaseUid;
            }
            if ($user->email_verified_at === null) {
                $user->email_verified_at = now();
            }
            $user->save();

            return $user;
        }

        $attributes = [
            'name'              => $name,
            'email'             => $email,
            'password'          => Str::random(32),
            'avatar'            => $firebaseUser['picture'] ?? null,
            'google_id'         => $googleId ?? $firebaseUid,
            'email_verified_at' => now(),
        ];

        if ($hasFirebaseCol) {
            $attributes['firebase_uid'] = $firebaseUid;
        }

        return User::create($attributes);
    }

    private function supportsFirebaseUidColumn(): bool
    {
        if (self::$hasFirebaseUidColumn === null) {
            try {
                self::$hasFirebaseUidColumn = Schema::hasColumn('users', 'firebase_uid');
            } catch (\Throwable) {
                self::$hasFirebaseUidColumn = false;
            }
        }

        return self::$hasFirebaseUidColumn;
    }

    private function formatUser(User $user): array
    {
        return [
            'id'                   => $user->id,
            'name'                 => $user->name,
            'email'                => $user->email,
            'avatar'               => $user->avatar,
            'height'               => $user->height,
            'weight'               => $user->weight,
            'target_weight'        => $user->target_weight,
            'age'                  => $user->age,
            'delivery_date'        => $user->delivery_date?->toDateString(),
            'is_onboarding_done'   => (bool) $user->is_onboarding_done,
            'health_data_complete' => $user->hasCompleteHealthData(),
        ];
    }
}