<?php

namespace Tests\Feature;

use App\Models\FoodLog;
use App\Models\Supplement;
use App\Models\SupplementLog;
use App\Models\User;
use App\Models\WaterIntake;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class OfflineFirstSyncTest extends TestCase
{
    protected function setUp(): void
    {
        parent::setUp();

        // Set up minimal in-memory SQLite tables matching live MySQL schema for isolated API sync testing.
        Schema::dropAllTables();

        Schema::create('users', function (Blueprint $table) {
            $table->id();
            $table->string('name');
            $table->string('email')->unique();
            $table->string('password');
            $table->boolean('is_onboarding_done')->default(false);
            $table->float('height')->nullable();
            $table->float('weight')->nullable();
            $table->float('target_weight')->nullable();
            $table->integer('age')->nullable();
            $table->date('delivery_date')->nullable();
            $table->timestamps();
        });

        Schema::create('personal_access_tokens', function (Blueprint $table) {
            $table->id();
            $table->morphs('tokenable');
            $table->string('name');
            $table->string('token', 64)->unique();
            $table->text('abilities')->nullable();
            $table->timestamp('last_used_at')->nullable();
            $table->timestamp('expires_at')->nullable();
            $table->timestamps();
        });

        Schema::create('food_nutrition', function (Blueprint $table) {
            $table->id();
            $table->string('name', 120)->unique();
            $table->string('category', 100)->nullable();
            $table->float('calories')->default(0);
            $table->float('fat')->default(0);
            $table->float('carbohydrate')->default(0);
            $table->float('protein')->default(0);
            $table->timestamps();
        });

        Schema::create('supplements', function (Blueprint $table) {
            $table->id();
            $table->string('name', 120)->unique();
            $table->text('composition')->nullable();
            $table->string('packaging', 190)->nullable();
            $table->text('usage_rule')->nullable();
            $table->string('image')->nullable();
            $table->timestamps();
        });

        Schema::create('food_logs', function (Blueprint $table) {
            $table->id();
            $table->unsignedBigInteger('user_id');
            $table->string('client_uuid', 64)->nullable();
            $table->unsignedBigInteger('makanan_id')->nullable();
            $table->string('nama_makanan');
            $table->decimal('weight', 8, 2);
            $table->decimal('kcal', 8, 2);
            $table->decimal('protein', 8, 2)->default(0);
            $table->decimal('carbs', 8, 2)->default(0);
            $table->decimal('fat', 8, 2)->default(0);
            $table->string('category')->nullable();
            $table->timestamps();
            $table->unique(['user_id', 'client_uuid']);
        });

        Schema::create('water_intakes', function (Blueprint $table) {
            $table->id();
            $table->unsignedBigInteger('user_id');
            $table->string('client_uuid', 64)->nullable();
            $table->unsignedInteger('amount_ml');
            $table->date('date');
            $table->timestamps();
            $table->unique(['user_id', 'client_uuid']);
        });

        Schema::create('water_intake_adjustments', function (Blueprint $table) {
            $table->id();
            $table->unsignedBigInteger('user_id');
            $table->string('client_uuid', 64);
            $table->unsignedInteger('amount_ml');
            $table->date('date');
            $table->timestamps();
            $table->unique(['user_id', 'client_uuid']);
        });

        Schema::create('supplement_logs', function (Blueprint $table) {
            $table->id();
            $table->unsignedBigInteger('user_id');
            $table->string('client_uuid', 64)->nullable();
            $table->unsignedBigInteger('supplement_id')->nullable();
            $table->string('nama_suplemen');
            $table->text('komposisi')->nullable();
            $table->string('kemasan')->nullable();
            $table->text('aturan_pakai')->nullable();
            $table->string('gambar')->nullable();
            $table->string('source')->nullable();
            $table->string('reminder_time', 5)->nullable();
            $table->boolean('is_taken')->default(false);
            $table->timestamps();
            $table->unique(['user_id', 'client_uuid']);
        });
    }

    public function test_catalog_version_and_incremental_sync(): void
    {
        \App\Models\Food::create([
            'name'         => 'Apel',
            'category'     => 'Buah',
            'calories'     => 52,
            'protein'      => 0.3,
            'carbohydrate' => 13.8,
            'fat'          => 0.2,
        ]);

        Supplement::create([
            'name'        => 'Asam Folat 400 mcg',
            'composition' => 'Folic Acid 400 mcg',
            'packaging'   => '30 tablet',
            'usage_rule'  => '1x1',
            'image'       => 'folat.webp',
        ]);

        $v1 = $this->getJson('/api/catalog/version')
            ->assertOk()
            ->json('data.foods.version');

        $this->travel(5)->seconds();

        \App\Models\Food::create([
            'name'         => 'Daun Katuk',
            'category'     => 'Sayuran',
            'calories'     => 59,
            'protein'      => 6.4,
            'carbohydrate' => 5.0,
            'fat'          => 2.0,
        ]);

        $v2 = $this->getJson('/api/catalog/version')
            ->assertOk()
            ->json('data.foods.version');

        $this->assertNotEquals($v1, $v2);

        $since = now()->subSeconds(3)->toDateTimeString();
        $delta = $this->getJson('/api/foods?updated_since=' . urlencode($since))
            ->assertOk()
            ->json('data');

        $this->assertCount(1, $delta);
        $this->assertEquals('Daun Katuk', $delta[0]['nama_makanan']);
    }

    public function test_idempotent_sync_and_account_isolation(): void
    {
        $userA = User::create([
            'name'     => 'User A',
            'email'    => 'a@example.com',
            'password' => 'secret',
        ]);
        $userB = User::create([
            'name'     => 'User B',
            'email'    => 'b@example.com',
            'password' => 'secret',
        ]);

        Sanctum::actingAs($userA);

        // Food log idempotency + historical logged_at preservation
        $payloadFood = [
            'client_uuid'  => '11111111-2222-4333-8444-555555555555',
            'logged_at'    => '2026-11-20 08:30:00',
            'nama_makanan' => 'Apel',
            'weight'       => 150,
            'kcal'         => 78,
            'protein'      => 0.45,
            'carbs'        => 20.7,
            'fat'          => 0.3,
            'category'     => 'Buah',
        ];

        $this->postJson('/api/food-logs', $payloadFood)->assertStatus(201);
        $this->postJson('/api/food-logs', $payloadFood)
            ->assertStatus(200)
            ->assertJson(['deduplicated' => true]);

        $this->assertEquals(1, FoodLog::where('user_id', $userA->id)->count());

        // All-history endpoint returns historical date entries
        $historyFood = $this->getJson('/api/food-logs?all=1&order=asc')
            ->assertOk()
            ->json('data');
        $this->assertCount(1, $historyFood);
        $this->assertEquals('Apel', $historyFood[0]['nama_makanan']);

        // Water add & reduce idempotency
        $this->postJson('/api/user/water-intake/add', [
            'amount'      => 500,
            'date'        => '2026-11-20',
            'client_uuid' => 'water-add-uuid-1',
        ])->assertOk()->assertJson(['total_ml' => 500]);

        $this->postJson('/api/user/water-intake/add', [
            'amount'      => 500,
            'date'        => '2026-11-20',
            'client_uuid' => 'water-add-uuid-1',
        ])->assertOk()->assertJson(['total_ml' => 500, 'deduplicated' => true]);

        $this->postJson('/api/user/water-intake/reduce', [
            'amount'      => 200,
            'date'        => '2026-11-20',
            'client_uuid' => 'water-reduce-uuid-1',
        ])->assertOk()->assertJson(['total_ml' => 300]);

        $this->postJson('/api/user/water-intake/reduce', [
            'amount'      => 200,
            'date'        => '2026-11-20',
            'client_uuid' => 'water-reduce-uuid-1',
        ])->assertOk()->assertJson(['total_ml' => 300, 'deduplicated' => true]);

        $this->getJson('/api/user/water-intake/history')
            ->assertOk()
            ->assertJsonCount(1, 'data');

        // Supplement log idempotency + relative image path support
        $payloadSupp = [
            'client_uuid'   => 'supp-uuid-1',
            'nama_suplemen' => 'Asam Folat 400 mcg',
            'gambar'        => 'images/suplement/folat.webp',
            'reminder_time' => '08:00',
            'is_taken'      => true,
        ];
        $this->postJson('/api/supplement-logs', $payloadSupp)->assertStatus(201);
        $this->postJson('/api/supplement-logs', $payloadSupp)
            ->assertStatus(200)
            ->assertJson(['deduplicated' => true]);
        $this->assertEquals(1, SupplementLog::where('user_id', $userA->id)->count());

        // Account B cannot see or mutate Account A's logs
        Sanctum::actingAs($userB);
        $this->getJson('/api/food-logs?all=1')->assertOk()->assertJsonCount(0, 'data');
        $this->getJson('/api/user/water-intake/history')->assertOk()->assertJsonCount(0, 'data');
        $this->getJson('/api/supplement-logs')->assertOk()->assertJsonCount(0, 'data');

        $userAFoodId = FoodLog::where('user_id', $userA->id)->first()->id;
        $this->deleteJson("/api/food-logs/{$userAFoodId}")->assertStatus(404);
        $this->assertEquals(1, FoodLog::where('user_id', $userA->id)->count());
    }
}
