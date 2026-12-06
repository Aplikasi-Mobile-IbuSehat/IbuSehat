<?php

namespace App\Services\Workout;

/**
 * Menerjemahkan teks takaran latihan di katalog (kolom workout_exercises.duration)
 * menjadi angka yang bisa dicatat per set.
 *
 * Contoh:
 *   "3 × 10 reps"        -> 3 set, target 10, unit reps
 *   "3 × 8 reps/sisi"    -> 3 set, target 8,  unit reps
 *   "3 × 12 langkah"     -> 3 set, target 12, unit reps
 *   "4 × 20 detik"       -> 4 set, target 20, unit detik
 *   "10 mnt"             -> 1 set, target 10, unit menit
 */
class ExercisePrescription
{
    public const DEFAULT_REST_SECONDS = 60;

    /**
     * @return array{sets: int, target: int, unit: string}
     */
    public static function parse(?string $text): array
    {
        $text = mb_strtolower(trim((string) $text));

        if (preg_match('/(\d+)\s*[×x]\s*(\d+)\s*(detik|dtk|s\b)/u', $text, $m)) {
            return ['sets' => (int) $m[1], 'target' => (int) $m[2], 'unit' => 'detik'];
        }

        if (preg_match('/(\d+)\s*[×x]\s*(\d+)/u', $text, $m)) {
            return ['sets' => (int) $m[1], 'target' => (int) $m[2], 'unit' => 'reps'];
        }

        if (preg_match('/(\d+)\s*(mnt|menit)/u', $text, $m)) {
            return ['sets' => 1, 'target' => (int) $m[1], 'unit' => 'menit'];
        }

        if (preg_match('/(\d+)\s*(detik|dtk)/u', $text, $m)) {
            return ['sets' => 1, 'target' => (int) $m[1], 'unit' => 'detik'];
        }

        return ['sets' => 3, 'target' => 10, 'unit' => 'reps'];
    }

    /**
     * Perkiraan durasi (detik) satu latihan termasuk istirahat antar set.
     */
    public static function estimateSeconds(array $p, int $restSeconds = self::DEFAULT_REST_SECONDS): int
    {
        return match ($p['unit']) {
            'menit' => $p['target'] * 60,
            'detik' => $p['sets'] * ($p['target'] + $restSeconds),
            default => $p['sets'] * (40 + $restSeconds),
        };
    }
}
