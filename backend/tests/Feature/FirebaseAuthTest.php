<?php

namespace Tests\Feature;

use App\Models\User;
use App\Services\FirebaseAuthService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class FirebaseAuthTest extends TestCase
{
    use RefreshDatabase;

    public function test_firebase_login_creates_new_user_and_returns_sanctum_token(): void
    {
        $this->mock(FirebaseAuthService::class, function ($mock) {
            $mock->shouldReceive('verifyIdToken')
                ->once()
                ->with('valid-firebase-id-token')
                ->andReturn([
                    'uid'            => 'firebase-uid-12345',
                    'email'          => 'ibu.baru@example.com',
                    'email_verified' => true,
                    'name'           => 'Ibu Baru',
                    'picture'        => 'https://example.com/avatar.jpg',
                    'google_id'      => 'google-sub-12345',
                ]);
        });

        $response = $this->postJson('/api/auth/firebase', [
            'id_token' => 'valid-firebase-id-token',
        ]);

        $response->assertOk()
            ->assertJsonStructure([
                'token',
                'user' => [
                    'id',
                    'name',
                    'email',
                    'avatar',
                    'is_onboarding_done',
                    'health_data_complete',
                ],
            ]);

        $this->assertDatabaseHas('users', [
            'email'        => 'ibu.baru@example.com',
            'firebase_uid' => 'firebase-uid-12345',
            'google_id'    => 'google-sub-12345',
        ]);
    }

    public function test_firebase_login_links_existing_legacy_user_without_duplicating_account(): void
    {
        $legacyUser = User::create([
            'name'               => 'Ibu Lama',
            'email'              => 'ibu.lama@example.com',
            'password'           => 'secret-password',
            'google_id'          => 'legacy-google-sub-999',
            'is_onboarding_done' => true,
            'height'             => 160,
            'weight'             => 58,
            'target_weight'      => 52,
            'age'                => 29,
            'delivery_date'      => '2026-01-15',
        ]);

        $this->mock(FirebaseAuthService::class, function ($mock) {
            $mock->shouldReceive('verifyIdToken')
                ->once()
                ->with('legacy-user-firebase-token')
                ->andReturn([
                    'uid'            => 'new-firebase-uid-999',
                    'email'          => 'ibu.lama@example.com',
                    'email_verified' => true,
                    'name'           => 'Ibu Lama Updated',
                    'picture'        => 'https://example.com/new.jpg',
                    'google_id'      => 'legacy-google-sub-999',
                ]);
        });

        $response = $this->postJson('/api/auth/firebase', [
            'id_token' => 'legacy-user-firebase-token',
        ]);

        $response->assertOk()
            ->assertJsonPath('user.id', $legacyUser->id)
            ->assertJsonPath('user.is_onboarding_done', true)
            ->assertJsonPath('user.health_data_complete', true);

        $this->assertSame(1, User::count());
        $this->assertDatabaseHas('users', [
            'id'           => $legacyUser->id,
            'email'        => 'ibu.lama@example.com',
            'firebase_uid' => 'new-firebase-uid-999',
            'google_id'    => 'legacy-google-sub-999',
        ]);
    }

    public function test_firebase_login_rejects_invalid_token(): void
    {
        $this->mock(FirebaseAuthService::class, function ($mock) {
            $mock->shouldReceive('verifyIdToken')
                ->once()
                ->andReturnNull();
        });

        $response = $this->postJson('/api/auth/firebase', [
            'id_token' => 'invalid-token',
        ]);

        $response->assertStatus(401);
    }
}
