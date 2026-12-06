<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * Pencatat latihan:
 * - workout_routines      : rutinitas milik user (daftar latihan + target set).
 * - workout_sessions      : satu sesi latihan yang sudah diselesaikan.
 * - workout_session_sets  : tiap set yang dicatat dalam sesi (beban, reps/detik).
 */
return new class extends Migration
{
    public function up(): void
    {
        if (!Schema::hasTable('workout_routines')) {
            Schema::create('workout_routines', function (Blueprint $table) {
                $table->id();
                $table->foreignId('user_id')->constrained()->cascadeOnDelete();
                $table->string('name', 80);
                // [{name, target_muscle, equipment, image_asset, sets, target, unit, rest_seconds}]
                $table->json('exercises');
                $table->timestamps();

                $table->index(['user_id', 'updated_at']);
            });
        }

        if (!Schema::hasTable('workout_sessions')) {
            Schema::create('workout_sessions', function (Blueprint $table) {
                $table->id();
                $table->foreignId('user_id')->constrained()->cascadeOnDelete();
                $table->string('name', 80);
                $table->dateTime('started_at');
                $table->dateTime('finished_at');
                $table->unsignedInteger('duration_seconds')->default(0);
                $table->decimal('total_volume_kg', 10, 2)->default(0);
                $table->unsignedSmallInteger('total_sets')->default(0);
                $table->timestamps();

                $table->index(['user_id', 'finished_at']);
            });
        }

        if (!Schema::hasTable('workout_session_sets')) {
            Schema::create('workout_session_sets', function (Blueprint $table) {
                $table->id();
                $table->foreignId('workout_session_id')->constrained()->cascadeOnDelete();
                // Nama latihan yang dinormalisasi (huruf kecil), untuk "Terakhir kali".
                $table->string('exercise_key', 120);
                $table->string('exercise_name', 120);
                $table->unsignedSmallInteger('exercise_order')->default(0);
                $table->unsignedSmallInteger('set_number');
                $table->decimal('weight_kg', 6, 2)->nullable();
                $table->unsignedInteger('value')->default(0); // reps, detik, atau menit
                $table->string('unit', 10)->default('reps');  // reps | detik | menit
                $table->timestamps();

                $table->index(['exercise_key', 'workout_session_id']);
            });
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('workout_session_sets');
        Schema::dropIfExists('workout_sessions');
        Schema::dropIfExists('workout_routines');
    }
};
