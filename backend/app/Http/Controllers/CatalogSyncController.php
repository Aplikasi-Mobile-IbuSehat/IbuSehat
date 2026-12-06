<?php

namespace App\Http\Controllers;

use App\Models\Food;
use App\Models\Supplement;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class CatalogSyncController extends Controller
{
    public static function foodsMeta(bool $includeIds = false): array
    {
        $count = (int) Food::count();
        $maxId = (int) (Food::max('id') ?? 0);
        $maxUpdated = Food::max('updated_at') ?? Food::max('created_at');
        $maxUpdatedStr = $maxUpdated ? (string) $maxUpdated : null;

        $meta = [
            'count'          => $count,
            'max_id'         => $maxId,
            'max_updated_at' => $maxUpdatedStr,
            'version'        => sha1("foods:{$count}:{$maxId}:{$maxUpdatedStr}"),
        ];

        if ($includeIds) {
            $meta['ids'] = Food::orderBy('id')->pluck('id')->all();
        }

        return $meta;
    }

    public static function supplementsMeta(bool $includeIds = false): array
    {
        $count = (int) Supplement::count();
        $maxId = (int) (Supplement::max('id') ?? 0);
        $maxUpdated = Supplement::max('updated_at') ?? Supplement::max('created_at');
        $maxUpdatedStr = $maxUpdated ? (string) $maxUpdated : null;

        $meta = [
            'count'          => $count,
            'max_id'         => $maxId,
            'max_updated_at' => $maxUpdatedStr,
            'version'        => sha1("supplements:{$count}:{$maxId}:{$maxUpdatedStr}"),
        ];

        if ($includeIds) {
            $meta['ids'] = Supplement::orderBy('id')->pluck('id')->all();
        }

        return $meta;
    }

    public function version(Request $request): JsonResponse
    {
        $includeIds = $request->boolean('include_ids');

        return response()->json([
            'success' => true,
            'data'    => [
                'foods'       => self::foodsMeta($includeIds),
                'supplements' => self::supplementsMeta($includeIds),
            ],
        ]);
    }
}
