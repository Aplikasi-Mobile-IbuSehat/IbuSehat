<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/**
 * Rutinitas latihan milik satu user ("Rutinitas saya").
 */
class WorkoutRoutine extends Model
{
    protected $fillable = [
        'user_id',
        'name',
        'exercises',
    ];

    protected $casts = [
        'exercises' => 'array',
    ];

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }
}
