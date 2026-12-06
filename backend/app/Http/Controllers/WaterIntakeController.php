<?php

namespace App\Http\Controllers;

use App\Models\WaterIntake;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;
use Illuminate\Validation\Rule;

class WaterIntakeController extends Controller
{
    private const GOAL_ML = 2000;

    private static ?bool $hasClientUuidColumn = null;
    private static ?bool $hasAdjustmentsTable = null;

    private function supportsClientUuid(): bool
    {
        if (self::$hasClientUuidColumn === null) {
            try {
                self::$hasClientUuidColumn = Schema::hasColumn('water_intakes', 'client_uuid');
            } catch (\Throwable) {
                self::$hasClientUuidColumn = false;
            }
        }

        return self::$hasClientUuidColumn;
    }

    private function supportsAdjustmentsTable(): bool
    {
        if (self::$hasAdjustmentsTable === null) {
            try {
                self::$hasAdjustmentsTable = Schema::hasTable('water_intake_adjustments');
            } catch (\Throwable) {
                self::$hasAdjustmentsTable = false;
            }
        }

        return self::$hasAdjustmentsTable;
    }

    private function totalForDate(int $userId, string $date): int
    {
        return (int) WaterIntake::where('user_id', $userId)
            ->forDate($date)
            ->sum('amount_ml');
    }

    private function makeResponse(int $total, ?string $date = null, ?WaterIntake $log = null, bool $deduplicated = false): JsonResponse
    {
        $payload = [
            'success'      => true,
            'date'         => $date ?? now()->toDateString(),
            'water_intake' => $total,
            'goal_intake'  => self::GOAL_ML,
            'total_ml'     => $total,
        ];

        if ($log !== null) {
            $payload['data'] = $log;
        }
        if ($deduplicated) {
            $payload['deduplicated'] = true;
        }

        return response()->json($payload);
    }

    public function index(Request $request): JsonResponse
    {
        $date = $request->input('date', now()->toDateString());
        $total = $this->totalForDate((int) Auth::id(), $date);

        return $this->makeResponse($total, $date);
    }

    public function history(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'order'    => ['nullable', 'string', Rule::in(['asc', 'desc'])],
            'per_page' => ['nullable', 'integer', 'min:1', 'max:100'],
            'page'     => ['nullable', 'integer', 'min:1'],
        ]);

        $columns = ['id', 'user_id', 'amount_ml', 'date', 'created_at', 'updated_at'];
        if ($this->supportsClientUuid()) {
            $columns[] = 'client_uuid';
        }

        $perPage = $validated['per_page'] ?? 100;
        $order = $validated['order'] ?? 'asc';

        $query = WaterIntake::where('user_id', Auth::id())->select($columns);
        if ($order === 'asc') {
            $query->orderBy('id');
        } else {
            $query->orderByDesc('id');
        }

        $logs = $query->paginate($perPage)->appends($request->query());

        return response()->json([
            'success'     => true,
            'goal_intake' => self::GOAL_ML,
            'data'        => $logs->items(),
            'meta'        => [
                'current_page' => $logs->currentPage(),
                'last_page'    => $logs->lastPage(),
                'per_page'     => $logs->perPage(),
                'total'        => $logs->total(),
            ],
        ]);
    }

    public function weekly(Request $request): JsonResponse
    {
        $endDate   = Carbon::today();
        $startDate = Carbon::today()->subDays(6);

        $rows = WaterIntake::where('user_id', Auth::id())
            ->forWeek($startDate->toDateString(), $endDate->toDateString())
            ->selectRaw('date, SUM(amount_ml) as total_ml')
            ->groupBy('date')
            ->orderBy('date')
            ->get()
            ->keyBy(fn ($r) => $r->date->toDateString());

        $days = [];
        for ($i = 6; $i >= 0; $i--) {
            $date        = Carbon::today()->subDays($i)->toDateString();
            $days[$date] = [
                'date'     => $date,
                'total_ml' => (int) ($rows[$date]->total_ml ?? 0),
                'goal_ml'  => self::GOAL_ML,
                'achieved' => (int) ($rows[$date]->total_ml ?? 0) >= self::GOAL_ML,
            ];
        }

        return response()->json([
            'success' => true,
            'data'    => array_values($days),
        ]);
    }

    public function add(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'amount'      => ['required', 'integer', 'min:1', 'max:5000'],
            'date'        => ['nullable', 'date'],
            'client_uuid' => ['nullable', 'string', 'max:64'],
        ]);

        $userId = (int) Auth::id();
        $date = !empty($validated['date'])
            ? Carbon::parse($validated['date'])->toDateString()
            : now()->toDateString();
        $clientUuid = !empty($validated['client_uuid']) ? trim($validated['client_uuid']) : null;
        $hasUuid = $this->supportsClientUuid();

        if ($hasUuid && $clientUuid !== null) {
            $existing = WaterIntake::where('user_id', $userId)
                ->where('client_uuid', $clientUuid)
                ->first();
            if ($existing) {
                return $this->makeResponse($this->totalForDate($userId, $date), $date, $existing, true);
            }
        }

        $attributes = [
            'user_id'   => $userId,
            'amount_ml' => $validated['amount'],
            'date'      => $date,
        ];
        if ($hasUuid && $clientUuid !== null) {
            $attributes['client_uuid'] = $clientUuid;
        }

        try {
            $log = WaterIntake::create($attributes);
        } catch (UniqueConstraintViolationException) {
            if ($hasUuid && $clientUuid !== null) {
                $existing = WaterIntake::where('user_id', $userId)
                    ->where('client_uuid', $clientUuid)
                    ->first();
                if ($existing) {
                    return $this->makeResponse($this->totalForDate($userId, $date), $date, $existing, true);
                }
            }
            throw new \RuntimeException('Gagal menyimpan asupan air.');
        }

        return $this->makeResponse($this->totalForDate($userId, $date), $date, $log);
    }

    public function reduce(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'amount'      => ['required', 'integer', 'min:1', 'max:5000'],
            'date'        => ['nullable', 'date'],
            'client_uuid' => ['nullable', 'string', 'max:64'],
        ]);

        $userId = (int) Auth::id();
        $date = !empty($validated['date'])
            ? Carbon::parse($validated['date'])->toDateString()
            : now()->toDateString();
        $clientUuid = !empty($validated['client_uuid']) ? trim($validated['client_uuid']) : null;
        $hasAdjTable = $this->supportsAdjustmentsTable();

        $deduplicated = false;

        DB::transaction(function () use ($userId, $date, $validated, $clientUuid, $hasAdjTable, &$deduplicated) {
            if ($hasAdjTable && $clientUuid !== null) {
                $alreadyApplied = DB::table('water_intake_adjustments')
                    ->where('user_id', $userId)
                    ->where('client_uuid', $clientUuid)
                    ->exists();
                if ($alreadyApplied) {
                    $deduplicated = true;
                    return;
                }

                DB::table('water_intake_adjustments')->insert([
                    'user_id'     => $userId,
                    'client_uuid' => $clientUuid,
                    'amount_ml'   => $validated['amount'],
                    'date'        => $date,
                    'created_at'  => now(),
                    'updated_at'  => now(),
                ]);
            }

            $toReduce = (int) $validated['amount'];

            $logs = WaterIntake::where('user_id', $userId)
                ->forDate($date)
                ->orderByDesc('created_at')
                ->orderByDesc('id')
                ->get();

            foreach ($logs as $log) {
                if ($toReduce <= 0) {
                    break;
                }

                if ($log->amount_ml <= $toReduce) {
                    $toReduce -= $log->amount_ml;
                    $log->delete();
                } else {
                    $log->amount_ml -= $toReduce;
                    $log->save();
                    $toReduce = 0;
                }
            }
        });

        return $this->makeResponse($this->totalForDate($userId, $date), $date, null, $deduplicated);
    }

    public function destroy(int $id): JsonResponse
    {
        $log = WaterIntake::where('id', $id)
            ->where('user_id', Auth::id())
            ->first();

        if (!$log) {
            return response()->json([
                'success' => false,
                'message' => 'Data tidak ditemukan atau akses ditolak.',
            ], 404);
        }

        $log->delete();

        return response()->json([
            'success' => true,
            'message' => 'Catatan minum air berhasil dihapus.',
        ]);
    }
}
