<?php

namespace App\Http\Controllers;

use App\Models\WorkoutSession;
use App\Models\WorkoutSessionSet;
use App\Services\StreakService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;

/**
 * Menyimpan sesi latihan yang selesai, dan menyediakan data "Terakhir kali"
 * per latihan.
 */
class WorkoutSessionController extends Controller
{
    /**
     * POST /api/workout-sessions
     */
    public function store(Request $request, StreakService $streaks): JsonResponse
    {
        $data = $request->validate([
            'name'                        => ['required', 'string', 'max:80'],
            'started_at'                  => ['required', 'date'],
            'duration_seconds'            => ['required', 'integer', 'min:0', 'max:43200'],
            'exercises'                   => ['required', 'array', 'min:1', 'max:30'],
            'exercises.*.name'            => ['required', 'string', 'max:120'],
            'exercises.*.sets'            => ['required', 'array', 'max:30'],
            'exercises.*.sets.*.weight_kg' => ['nullable', 'numeric', 'min:0', 'max:500'],
            'exercises.*.sets.*.value'    => ['required', 'integer', 'min:0', 'max:1000'],
            'exercises.*.sets.*.unit'     => ['required', 'in:reps,detik,menit'],
        ]);

        $user = $request->user();
        $rows = [];
        $volume = 0.0;

        foreach ($data['exercises'] as $order => $exercise) {
            $name = trim(strip_tags($exercise['name']));

            foreach (array_values($exercise['sets']) as $i => $set) {
                $weight = isset($set['weight_kg']) ? round((float) $set['weight_kg'], 2) : null;
                $value  = (int) $set['value'];

                if ($set['unit'] === 'reps' && $weight !== null) {
                    $volume += $weight * $value;
                }

                $rows[] = [
                    'exercise_key'   => WorkoutSessionSet::keyFor($name),
                    'exercise_name'  => mb_substr($name, 0, 120),
                    'exercise_order' => $order,
                    'set_number'     => $i + 1,
                    'weight_kg'      => $weight,
                    'value'          => $value,
                    'unit'           => $set['unit'],
                ];
            }
        }

        if ($rows === []) {
            return response()->json([
                'message' => 'Belum ada set yang selesai. Centang minimal satu set sebelum menyimpan.',
            ], 422);
        }

        $duration = (int) $data['duration_seconds'];
        $startedAt = Carbon::parse($data['started_at']);

        $session = DB::transaction(function () use ($user, $data, $rows, $volume, $duration, $startedAt) {
            $session = WorkoutSession::create([
                'user_id'          => $user->id,
                'name'             => trim(strip_tags($data['name'])),
                'started_at'       => $startedAt,
                'finished_at'      => $startedAt->copy()->addSeconds($duration),
                'duration_seconds' => $duration,
                'total_volume_kg'  => round($volume, 2),
                'total_sets'       => count($rows),
            ]);

            $session->sets()->createMany($rows);

            return $session;
        });

        // Sesi selesai = satu hari aktif (streak + menit latihan di Progress).
        $streak = null;
        try {
            $streak = $streaks->completeWorkout($user->id, null, $duration);
        } catch (\Throwable $e) {
            Log::error('Gagal memperbarui streak dari sesi latihan', ['error' => $e->getMessage()]);
        }

        return response()->json([
            'data' => [
                'id'               => $session->id,
                'total_sets'       => $session->total_sets,
                'total_volume_kg'  => $session->total_volume_kg,
                'duration_seconds' => $session->duration_seconds,
            ],
            'streak' => $streak,
        ], 201);
    }

    /**
     * GET /api/workout-sessions/last-sets?names[]=Push%20Up&names[]=Sit%20Up
     *
     * Untuk tiap latihan: set-set dari sesi terakhir user yang memuat latihan itu.
     */
    public function lastSets(Request $request): JsonResponse
    {
        $data = $request->validate([
            'names'   => ['required', 'array', 'max:30'],
            'names.*' => ['string', 'max:120'],
        ]);

        $userId = $request->user()->id;
        $result = [];

        foreach (array_unique($data['names']) as $name) {
            $key = WorkoutSessionSet::keyFor($name);

            $lastSessionId = WorkoutSessionSet::query()
                ->join('workout_sessions', 'workout_sessions.id', '=', 'workout_session_sets.workout_session_id')
                ->where('workout_sessions.user_id', $userId)
                ->where('workout_session_sets.exercise_key', $key)
                ->orderByDesc('workout_sessions.finished_at')
                ->value('workout_sessions.id');

            if ($lastSessionId === null) {
                continue;
            }

            $result[$name] = WorkoutSessionSet::where('workout_session_id', $lastSessionId)
                ->where('exercise_key', $key)
                ->orderBy('set_number')
                ->get(['set_number', 'weight_kg', 'value', 'unit']);
        }

        return response()->json(['data' => (object) $result]);
    }
}
