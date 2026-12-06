<?php

namespace App\Http\Controllers;

use App\Models\SupplementLog;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Http\Request;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\Schema;
use Illuminate\Validation\Rule;

class SupplementLogController extends Controller
{
    private static ?bool $hasClientUuidColumn = null;

    private function supportsClientUuid(): bool
    {
        if (self::$hasClientUuidColumn === null) {
            try {
                self::$hasClientUuidColumn = Schema::hasColumn('supplement_logs', 'client_uuid');
            } catch (\Throwable) {
                self::$hasClientUuidColumn = false;
            }
        }

        return self::$hasClientUuidColumn;
    }

    private function imageValidationRule(): \Closure
    {
        return function (string $attribute, mixed $value, \Closure $fail): void {
            if ($value === null || $value === '') {
                return;
            }
            if (!is_string($value)) {
                $fail("Field {$attribute} tidak valid.");
                return;
            }
            if (filter_var($value, FILTER_VALIDATE_URL)) {
                return;
            }
            // Allow catalog relative image paths or filenames stored offline.
            if (preg_match('/^[A-Za-z0-9_\-\.\/]+$/', $value) === 1 && !str_contains($value, '..')) {
                return;
            }
            $fail("Field {$attribute} harus berupa URL atau path gambar yang valid.");
        };
    }

    public function index(Request $request)
    {
        $validated = $request->validate([
            'date'     => ['nullable', 'date'],
            'order'    => ['nullable', 'string', Rule::in(['asc', 'desc'])],
            'per_page' => ['nullable', 'integer', 'min:1', 'max:100'],
            'page'     => ['nullable', 'integer', 'min:1'],
        ]);

        $columns = [
            'id',
            'user_id',
            'supplement_id',
            'nama_suplemen',
            'komposisi',
            'kemasan',
            'aturan_pakai',
            'gambar',
            'source',
            'reminder_time',
            'is_taken',
            'created_at',
            'updated_at',
        ];
        if ($this->supportsClientUuid()) {
            $columns[] = 'client_uuid';
        }

        $query = SupplementLog::query()
            ->where('user_id', Auth::id())
            ->select($columns);

        if (!empty($validated['date'])) {
            $query->whereDate('created_at', $validated['date']);
        }

        $perPage = $validated['per_page'] ?? 30;
        $order = $validated['order'] ?? 'desc';
        if ($order === 'asc') {
            $query->orderBy('id');
        } else {
            $query->orderByDesc('created_at');
        }

        $logs = $query
            ->paginate($perPage)
            ->appends($request->query());

        return response()->json([
            'success' => true,
            'data'    => $logs->items(),
            'meta'    => [
                'current_page' => $logs->currentPage(),
                'last_page'    => $logs->lastPage(),
                'per_page'     => $logs->perPage(),
                'total'        => $logs->total(),
            ],
        ]);
    }

    public function store(Request $request)
    {
        $validated = $request->validate([
            'client_uuid'   => ['nullable', 'string', 'max:64'],
            'logged_at'     => ['nullable', 'date'],
            'supplement_id' => ['nullable', 'integer', 'min:1'],
            'nama_suplemen' => ['required', 'string', 'max:190'],
            'komposisi'     => ['nullable', 'string'],
            'kemasan'       => ['nullable', 'string', 'max:190'],
            'aturan_pakai'  => ['nullable', 'string'],
            'gambar'        => ['nullable', 'string', 'max:255', $this->imageValidationRule()],
            'source'        => ['nullable', 'string', 'max:100'],
            'reminder_time' => ['nullable', 'date_format:H:i'],
            'is_taken'      => ['nullable', 'boolean'],
        ]);

        $userId = Auth::id();
        $clientUuid = !empty($validated['client_uuid']) ? trim($validated['client_uuid']) : null;
        $hasUuid = $this->supportsClientUuid();

        if ($hasUuid && $clientUuid !== null) {
            $existing = SupplementLog::where('user_id', $userId)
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

        $log = new SupplementLog([
            'user_id'       => $userId,
            'supplement_id' => $validated['supplement_id'] ?? null,
            'nama_suplemen' => trim($validated['nama_suplemen']),
            'komposisi'     => $validated['komposisi'] ?? null,
            'kemasan'       => $validated['kemasan'] ?? null,
            'aturan_pakai'  => $validated['aturan_pakai'] ?? null,
            'gambar'        => $validated['gambar'] ?? null,
            'source'        => $validated['source'] ?? 'Dicatat manual oleh pengguna',
            'reminder_time' => $validated['reminder_time'] ?? null,
            'is_taken'      => $validated['is_taken'] ?? false,
        ]);

        if ($hasUuid && $clientUuid !== null) {
            $log->client_uuid = $clientUuid;
        }

        if (!empty($validated['logged_at'])) {
            $parsedDate = Carbon::parse($validated['logged_at']);
            $log->created_at = $parsedDate;
            $log->updated_at = $parsedDate;
        }

        try {
            $log->save();
        } catch (UniqueConstraintViolationException) {
            if ($hasUuid && $clientUuid !== null) {
                $existing = SupplementLog::where('user_id', $userId)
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
            throw new \RuntimeException('Gagal menyimpan catatan suplemen.');
        }

        return response()->json([
            'success' => true,
            'data'    => $log,
        ], 201);
    }

    public function update(Request $request, $id)
    {
        $log = SupplementLog::where('id', $id)
            ->where('user_id', Auth::id())
            ->first();

        if (!$log) {
            return response()->json([
                'success' => false,
                'message' => 'Supplement log not found or access denied.',
            ], 404);
        }

        $validated = $request->validate([
            'supplement_id' => ['sometimes', 'nullable', 'integer', 'min:1'],
            'nama_suplemen' => ['sometimes', 'required', 'string', 'max:190'],
            'komposisi'     => ['sometimes', 'nullable', 'string'],
            'kemasan'       => ['sometimes', 'nullable', 'string', 'max:190'],
            'aturan_pakai'  => ['sometimes', 'nullable', 'string'],
            'gambar'        => ['sometimes', 'nullable', 'string', 'max:255', $this->imageValidationRule()],
            'source'        => ['sometimes', 'nullable', 'string', 'max:100'],
            'reminder_time' => ['sometimes', 'nullable', 'date_format:H:i'],
            'is_taken'      => ['sometimes', 'boolean'],
        ]);

        if (isset($validated['nama_suplemen'])) {
            $validated['nama_suplemen'] = trim($validated['nama_suplemen']);
        }

        $log->fill($validated);
        $log->save();

        return response()->json([
            'success' => true,
            'data'    => $log,
        ]);
    }

    public function destroy($id)
    {
        $log = SupplementLog::where('id', $id)
            ->where('user_id', Auth::id())
            ->first();

        if (!$log) {
            return response()->json([
                'success' => false,
                'message' => 'Supplement log not found or access denied.',
            ], 404);
        }

        $log->delete();

        return response()->json([
            'success' => true,
            'message' => 'Supplement log deleted successfully.',
        ]);
    }
}
