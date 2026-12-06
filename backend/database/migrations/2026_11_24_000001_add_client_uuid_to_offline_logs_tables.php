<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        foreach (['food_logs', 'water_intakes', 'supplement_logs'] as $tableName) {
            if (Schema::hasTable($tableName) && !Schema::hasColumn($tableName, 'client_uuid')) {
                Schema::table($tableName, function (Blueprint $table) use ($tableName) {
                    $table->string('client_uuid', 64)->nullable()->after('user_id');
                    $table->unique(['user_id', 'client_uuid'], "{$tableName}_user_client_uuid_unique");
                });
            }
        }

        if (!Schema::hasTable('water_intake_adjustments')) {
            Schema::create('water_intake_adjustments', function (Blueprint $table) {
                $table->id();
                $table->unsignedBigInteger('user_id');
                $table->string('client_uuid', 64);
                $table->unsignedInteger('amount_ml');
                $table->date('date');
                $table->timestamps();

                $table->unique(['user_id', 'client_uuid'], 'water_adj_user_client_uuid_unique');
                $table->index(['user_id', 'date']);
            });
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('water_intake_adjustments');

        foreach (['food_logs', 'water_intakes', 'supplement_logs'] as $tableName) {
            if (Schema::hasTable($tableName) && Schema::hasColumn($tableName, 'client_uuid')) {
                Schema::table($tableName, function (Blueprint $table) use ($tableName) {
                    $table->dropUnique("{$tableName}_user_client_uuid_unique");
                    $table->dropColumn('client_uuid');
                });
            }
        }
    }
};
