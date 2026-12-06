<?php

namespace App\Http\Controllers;

use App\Services\Workout\ExercisePrescription;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Collection;

/**
 * Template latihan siap pakai dan katalog latihan untuk "Pilih olahraga" /
 * "Tambah latihan".
 *
 * Isinya hanya gerakan yang punya video (30 klip ringan, aman untuk ibu
 * pascapersalinan). Video & sampul tiap gerakan ada di aplikasi mobile
 * (lib/utils/postpartum_moves.dart) dengan kunci nama gerakan.
 *
 * Program lama di tabel workout_programs / workout_exercises tidak dihapus,
 * hanya tidak ditampilkan karena belum punya video.
 */
class WorkoutTemplateController extends Controller
{
    private const SETS = 3;
    private const TARGET_SECONDS = 30;
    private const REST_SECONDS = 20;

    /**
     * Semua gerakan: nama => [otot sasaran, alat].
     */
    private const MOVES = [
        'Squat Badan'                 => ['Kaki & Bokong', 'None'],
        'Glute Bridge dengan Bola'    => ['Bokong & Core', 'Bola yoga'],
        "Child's Pose"                => ['Punggung & Pinggul', 'Matras'],
        'Bicep Curl Dumbbell'         => ['Lengan', 'Dumbbell ringan'],
        'Tekuk Samping Berdiri'       => ['Pinggang', 'None'],
        'Langkah Samping dengan Band' => ['Pinggul & Bokong', 'Resistance band'],
        'Napas Duduk Bersila'         => ['Pernapasan', 'Matras'],
        'Peregangan Lengan Duduk'     => ['Bahu & Lengan', 'Matras'],
        'Low Lunge'                   => ['Pinggul & Kaki', 'Matras'],
        'Ayun Lengan Berdiri'         => ['Bahu', 'None'],
        'Peregangan Punggung & Bahu'  => ['Punggung & Bahu', 'None'],
        'Putar Pinggul'               => ['Pinggul', 'None'],
        'Squat dengan Band'           => ['Kaki & Bokong', 'Resistance band'],
        'Side Lunge dengan Band'      => ['Kaki & Pinggul', 'Resistance band'],
        'Lunge'                       => ['Kaki & Bokong', 'None'],
        'Tekuk Samping'               => ['Pinggang', 'Matras'],
        'Triangle Pose'               => ['Pinggang & Kaki', 'Matras'],
        'Squat Lebar'                 => ['Kaki & Bokong', 'None'],
        'Cat-Cow'                     => ['Punggung & Core', 'Matras'],
        'Putar Badan Duduk'           => ['Punggung & Core', 'Matras'],
        'Raih Lengan ke Atas'         => ['Bahu & Punggung', 'None'],
        'Raih Lengan Duduk'           => ['Bahu & Lengan', 'Matras'],
        'Angkat Kaki Samping'         => ['Pinggul & Bokong', 'Matras'],
        'Tabletop ke Downward Dog'    => ['Core & Bahu', 'Matras'],
        'Tree Pose'                   => ['Keseimbangan & Kaki', 'Matras'],
        'Namaste Raih ke Atas'        => ['Bahu', 'None'],
        'Plank Lengan Berlutut'       => ['Core', 'Matras'],
        'Napas Berdiri Namaste'       => ['Pernapasan', 'None'],
        'Goddess Pose'                => ['Kaki & Pinggul', 'Matras'],
        'Chest Press Band Duduk'      => ['Dada & Lengan', 'Resistance band'],
    ];

    /**
     * 6 program, masing-masing 5 gerakan yang diacak dari 30 gerakan di atas.
     * [id, nama, level, gambar, gerakan].
     */
    private const PROGRAMS = [
        ['pemulihan-lembut', 'Pemulihan Lembut', 'Pemula', 'pilates_dinding.png',
            ['Tree Pose', 'Putar Badan Duduk', 'Napas Duduk Bersila', 'Squat dengan Band', 'Cat-Cow']],
        ['gerak-pagi-ringan', 'Gerak Pagi Ringan', 'Pemula', 'exercise_warmup.png',
            ['Ayun Lengan Berdiri', "Child's Pose", 'Low Lunge', 'Raih Lengan Duduk', 'Bicep Curl Dumbbell']],
        ['lentur-rileks', 'Lentur & Rileks', 'Pemula', 'exercise_cooldown.png',
            ['Tekuk Samping', 'Putar Pinggul', 'Napas Berdiri Namaste', 'Peregangan Lengan Duduk', 'Lunge']],
        ['inti-panggul', 'Inti & Panggul', 'Menengah', 'program_abs.png',
            ['Tabletop ke Downward Dog', 'Glute Bridge dengan Bola', 'Goddess Pose', 'Tekuk Samping Berdiri', 'Plank Lengan Berlutut']],
        ['kuat-stabil', 'Kuat & Stabil', 'Menengah', 'latihan_mikro.png',
            ['Triangle Pose', 'Peregangan Punggung & Bahu', 'Raih Lengan ke Atas', 'Side Lunge dengan Band', 'Langkah Samping dengan Band']],
        ['kekuatan-tubuh', 'Kekuatan Seluruh Tubuh', 'Pemula', 'exercise_squat.png',
            ['Namaste Raih ke Atas', 'Squat Badan', 'Chest Press Band Duduk', 'Angkat Kaki Samping', 'Squat Lebar']],
    ];

    /**
     * GET /api/workout-templates — 6 program bervideo.
     */
    public function index(): JsonResponse
    {
        $templates = [];

        foreach (self::PROGRAMS as [$id, $name, $level, $image, $moves]) {
            $items = collect($moves)->map(fn (string $move) => $this->moveJson($move, $level))->values();
            $seconds = $items->sum(fn ($i) => ExercisePrescription::estimateSeconds($i, self::REST_SECONDS));

            $templates[] = [
                'id'                => $id,
                'program_id'        => null,
                'program_name'      => $name,
                'level'             => $level,
                'name'              => $name,
                'image_asset'       => $image,
                'estimated_minutes' => max(5, (int) (round($seconds / 60 / 5) * 5)),
                'muscles'           => $this->topMuscles($items),
                'exercises'         => $items,
            ];
        }

        return response()->json(['data' => $templates]);
    }

    /**
     * GET /api/workout-exercises — katalog 30 gerakan bervideo.
     */
    public function exercises(): JsonResponse
    {
        $levels = [];
        foreach (self::PROGRAMS as [, , $level, , $moves]) {
            foreach ($moves as $move) {
                $levels[$move] = $level;
            }
        }

        $items = collect(array_keys(self::MOVES))
            ->sort(fn ($a, $b) => strcasecmp($a, $b))
            ->map(fn (string $move) => $this->moveJson($move, $levels[$move] ?? 'Pemula'))
            ->values();

        return response()->json(['data' => $items]);
    }

    private function moveJson(string $move, string $level): array
    {
        [$muscle, $equipment] = self::MOVES[$move];

        return [
            'id'            => 'mv-' . md5($move),
            'name'          => $move,
            'target_muscle' => $muscle,
            'equipment'     => $equipment,
            'image_asset'   => null,
            'difficulty'    => $level,
            'sets'          => self::SETS,
            'target'        => self::TARGET_SECONDS,
            'unit'          => 'detik',
            'rest_seconds'  => self::REST_SECONDS,
        ];
    }

    /**
     * Tiga otot yang paling sering dilatih dalam template.
     *
     * @param  Collection<int, array>  $items
     * @return array<int, string>
     */
    private function topMuscles(Collection $items): array
    {
        $counts = [];

        foreach ($items as $item) {
            foreach (preg_split('/\s*(&|,|\/)\s*/u', (string) $item['target_muscle']) as $muscle) {
                $muscle = trim($muscle);
                if ($muscle === '') {
                    continue;
                }
                $counts[$muscle] = ($counts[$muscle] ?? 0) + 1;
            }
        }

        arsort($counts);

        return array_slice(array_keys($counts), 0, 3);
    }
}
