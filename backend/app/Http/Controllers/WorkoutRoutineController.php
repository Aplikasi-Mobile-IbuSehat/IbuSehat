<?php

namespace App\Http\Controllers;

use App\Models\WorkoutRoutine;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/**
 * "Rutinitas saya": daftar latihan buatan user. Semua query dibatasi ke
 * user yang sedang login.
 */
class WorkoutRoutineController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $routines = WorkoutRoutine::where('user_id', $request->user()->id)
            ->orderByDesc('updated_at')
            ->get(['id', 'name', 'exercises', 'updated_at']);

        return response()->json(['data' => $routines]);
    }

    public function store(Request $request): JsonResponse
    {
        $routine = WorkoutRoutine::create([
            'user_id'   => $request->user()->id,
            ...$this->validated($request),
        ]);

        return response()->json(['data' => $routine], 201);
    }

    public function update(Request $request, int $id): JsonResponse
    {
        $routine = WorkoutRoutine::where('user_id', $request->user()->id)->find($id);

        if ($routine === null) {
            return $this->notFound();
        }

        $routine->update($this->validated($request));

        return response()->json(['data' => $routine]);
    }

    public function destroy(Request $request, int $id): JsonResponse
    {
        $routine = WorkoutRoutine::where('user_id', $request->user()->id)->find($id);

        if ($routine === null) {
            return $this->notFound();
        }

        $routine->delete();

        return response()->json(['success' => true]);
    }

    private function validated(Request $request): array
    {
        $data = $request->validate([
            'name'                        => ['required', 'string', 'max:80'],
            'exercises'                   => ['required', 'array', 'min:1', 'max:30'],
            'exercises.*.name'            => ['required', 'string', 'max:120'],
            'exercises.*.target_muscle'   => ['nullable', 'string', 'max:120'],
            'exercises.*.equipment'       => ['nullable', 'string', 'max:120'],
            'exercises.*.image_asset'     => ['nullable', 'string', 'max:255'],
            'exercises.*.sets'            => ['required', 'integer', 'min:1', 'max:20'],
            'exercises.*.target'          => ['required', 'integer', 'min:1', 'max:1000'],
            'exercises.*.unit'            => ['required', 'in:reps,detik,menit'],
            'exercises.*.rest_seconds'    => ['nullable', 'integer', 'min:0', 'max:600'],
        ]);

        $data['name'] = trim(strip_tags($data['name']));
        $data['exercises'] = array_map(fn (array $e) => [
            'name'          => trim(strip_tags($e['name'])),
            'target_muscle' => isset($e['target_muscle']) ? strip_tags($e['target_muscle']) : null,
            'equipment'     => isset($e['equipment']) ? strip_tags($e['equipment']) : null,
            'image_asset'   => $e['image_asset'] ?? null,
            'sets'          => (int) $e['sets'],
            'target'        => (int) $e['target'],
            'unit'          => $e['unit'],
            'rest_seconds'  => (int) ($e['rest_seconds'] ?? 60),
        ], $data['exercises']);

        return $data;
    }

    private function notFound(): JsonResponse
    {
        return response()->json(['message' => 'Rutinitas tidak ditemukan.'], 404);
    }
}
