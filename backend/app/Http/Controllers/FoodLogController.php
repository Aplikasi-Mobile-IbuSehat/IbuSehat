<?php

namespace App\Http\Controllers;

use App\Models\FoodLog;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Http\Request;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;
use Illuminate\Validation\Rule;

class FoodLogController extends Controller
{
    private static ?bool $hasClientUuidColumn = null;

    private function supportsClientUuid(): bool
    {
        if (self::$hasClientUuidColumn === null) {
            try {
                self::$hasClientUuidColumn = Schema::hasColumn('food_logs', 'client_uuid');
            } catch (\Throwable) {
                self::$hasClientUuidColumn = false;
            }
        }

        return self::$hasClientUuidColumn;
    }

    public function index(Request $request)
    {
        $validated = $request->validate([
            'date'     => ['nullable', 'date'],
            'all'      => ['nullable', 'boolean'],
            'order'    => ['nullable', 'string', Rule::in(['asc', 'desc'])],
            'per_page' => ['nullable', 'integer', 'min:1', 'max:100'],
            'page'     => ['nullable', 'integer', 'min:1'],
        ]);

        $fetchAllHistory = $request->boolean('all');
        $date = $validated['date'] ?? now()->toDateString();

        $columns = [
            'id', 'user_id', 'makanan_id', 'nama_makanan',
            'weight', 'kcal', 'protein', 'carbs', 'fat',
            'category', 'created_at', 'updated_at',
        ];
        if ($this->supportsClientUuid()) {
            $columns[] = 'client_uuid';
        }

        $query = FoodLog::query()
            ->where('user_id', Auth::id())
            ->select($columns);

        if (!$fetchAllHistory) {
            $query->whereDate('created_at', $date);
        }

        $perPage = $validated['per_page'] ?? 30;
        $order = $validated['order'] ?? ($fetchAllHistory ? 'asc' : 'desc');

        if ($order === 'asc') {
            $query->orderBy('id');
        } else {
            $query->orderByDesc('created_at');
        }

        $logs = $query
            ->paginate($perPage)
            ->appends($request->query());

        $summary = null;
        if (!$fetchAllHistory) {
            $summary = FoodLog::where('user_id', Auth::id())
                ->whereDate('created_at', $date)
                ->selectRaw('
                    COALESCE(SUM(kcal), 0)    as total_kcal,
                    COALESCE(SUM(protein), 0) as total_protein,
                    COALESCE(SUM(carbs), 0)   as total_carbs,
                    COALESCE(SUM(fat), 0)     as total_fat
                ')
                ->first();
        }

        return response()->json([
            'success' => true,
            'date'    => $fetchAllHistory ? null : $date,
            'data'    => $logs->items(),
            'summary' => $summary,
            'meta'    => [
                'current_page' => $logs->currentPage(),
                'last_page'    => $logs->lastPage(),
                'per_page'     => $logs->perPage(),
                'total'        => $logs->total(),
            ],
        ]);
    }

    public function summary(Request $request)
    {
        $validated = $request->validate([
            'from' => ['nullable', 'date'],
            'to'   => ['nullable', 'date'],
        ]);

        $from = $validated['from'] ?? now()->startOfWeek()->toDateString();
        $to   = $validated['to']   ?? now()->toDateString();

        $summary = FoodLog::where('user_id', Auth::id())
            ->whereBetween(DB::raw('DATE(created_at)'), [$from, $to])
            ->selectRaw('
                DATE(created_at)          as date,
                COALESCE(SUM(kcal), 0)    as total_kcal,
                COALESCE(SUM(protein), 0) as total_protein,
                COALESCE(SUM(carbs), 0)   as total_carbs,
                COALESCE(SUM(fat), 0)     as total_fat,
                COUNT(*)                  as total_entries
            ')
            ->groupBy(DB::raw('DATE(created_at)'))
            ->orderBy('date')
            ->get();

        return response()->json([
            'success' => true,
            'from'    => $from,
            'to'      => $to,
            'data'    => $summary,
        ]);
    }

    public function store(Request $request)
    {
        $validated = $request->validate([
            'client_uuid'  => 'nullable|string|max:64',
            'logged_at'    => 'nullable|date',
            'nama_makanan' => 'required|string|max:190',
            'weight'       => 'required|numeric|min:0|max:3000',
            'kcal'         => 'required|numeric|min:0|max:3000',
            'protein'      => 'required|numeric|min:0|max:500',
            'carbs'        => 'required|numeric|min:0|max:500',
            'fat'          => 'required|numeric|min:0|max:500',
            'makanan_id'   => 'nullable|integer',
            'category'     => 'nullable|string|max:100',
        ]);

        $userId = Auth::id();
        $clientUuid = !empty($validated['client_uuid']) ? trim($validated['client_uuid']) : null;
        $hasUuid = $this->supportsClientUuid();

        if ($hasUuid && $clientUuid !== null) {
            $existing = FoodLog::where('user_id', $userId)
                ->where('client_uuid', $clientUuid)
                ->first();
            if ($existing) {
                return response()->json([
                    'success'      => true,
                    'deduplicated' => true,
                    'data'         => $existing,
                ], 200);
            }
        }

        $log = new FoodLog();
        $log->user_id = $userId;
        if ($hasUuid && $clientUuid !== null) {
            $log->client_uuid = $clientUuid;
        }
        $log->makanan_id   = $validated['makanan_id'] ?? null;
        $log->nama_makanan = trim($validated['nama_makanan']);
        $log->weight       = $validated['weight'];
        $log->kcal         = $validated['kcal'];
        $log->protein      = $validated['protein'];
        $log->carbs        = $validated['carbs'];
        $log->fat          = $validated['fat'];
        $log->category     = $validated['category'] ?? '';

        if (!empty($validated['logged_at'])) {
            $parsedDate = Carbon::parse($validated['logged_at']);
            $log->created_at = $parsedDate;
            $log->updated_at = $parsedDate;
        }

        try {
            $log->save();
        } catch (UniqueConstraintViolationException) {
            if ($hasUuid && $clientUuid !== null) {
                $existing = FoodLog::where('user_id', $userId)
                    ->where('client_uuid', $clientUuid)
                    ->first();
                if ($existing) {
                    return response()->json([
                        'success'      => true,
                        'deduplicated' => true,
                        'data'         => $existing,
                    ], 200);
                }
            }
            throw new \RuntimeException('Gagal menyimpan catatan makanan.');
        }

        return response()->json([
            'success' => true,
            'data'    => $log,
        ], 201);
    }

    public function update(Request $request, $id)
    {
        $log = FoodLog::where('id', $id)
            ->where('user_id', Auth::id())
            ->first();

        if (!$log) {
            return response()->json([
                'success' => false,
                'message' => 'Food log not found or access denied.',
            ], 404);
        }

        $validated = $request->validate([
            'nama_makanan' => 'sometimes|required|string|max:190',
            'weight'       => 'sometimes|required|numeric|min:0|max:3000',
            'kcal'         => 'sometimes|required|numeric|min:0|max:3000',
            'protein'      => 'sometimes|required|numeric|min:0|max:500',
            'carbs'        => 'sometimes|required|numeric|min:0|max:500',
            'fat'          => 'sometimes|required|numeric|min:0|max:500',
            'category'     => 'sometimes|nullable|string|max:100',
        ]);

        if (isset($validated['nama_makanan'])) {
            $validated['nama_makanan'] = trim($validated['nama_makanan']);
        }

        $log->fill($validated);
        if ($request->has('makanan_id')) {
            $log->makanan_id = $request->makanan_id;
        }
        $log->save();

        return response()->json([
            'success' => true,
            'data'    => $log,
        ]);
    }

    public function destroy($id)
    {
        $log = FoodLog::where('id', $id)
            ->where('user_id', Auth::id())
            ->first();

        if (!$log) {
            return response()->json([
                'success' => false,
                'message' => 'Food log not found or access denied.',
            ], 404);
        }

        $log->delete();

        return response()->json([
            'success' => true,
            'message' => 'Food log deleted successfully.',
        ]);
    }
}
