<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/**
 * Satu set yang selesai dicatat dalam sebuah sesi latihan.
 */
class WorkoutSessionSet extends Model
{
    protected $fillable = [
        'workout_session_id',
        'exercise_key',
        'exercise_name',
        'exercise_order',
        'set_number',
        'weight_kg',
        'value',
        'unit',
    ];

    protected $casts = [
        'weight_kg' => 'float',
    ];

    public function session(): BelongsTo
    {
        return $this->belongsTo(WorkoutSession::class, 'workout_session_id');
    }

    /** Kunci nama latihan yang dinormalisasi untuk mencari "Terakhir kali". */
    public static function keyFor(string $name): string
    {
        return mb_substr(mb_strtolower(trim(preg_replace('/\s+/u', ' ', $name) ?? '')), 0, 120);
    }
}
