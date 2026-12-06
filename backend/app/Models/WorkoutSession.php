<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

/**
 * Satu sesi latihan yang sudah diselesaikan user.
 */
class WorkoutSession extends Model
{
    protected $fillable = [
        'user_id',
        'name',
        'started_at',
        'finished_at',
        'duration_seconds',
        'total_volume_kg',
        'total_sets',
    ];

    protected $casts = [
        'started_at'      => 'datetime',
        'finished_at'     => 'datetime',
        'total_volume_kg' => 'float',
    ];

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function sets(): HasMany
    {
        return $this->hasMany(WorkoutSessionSet::class);
    }
}
