<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\ClassSession;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Pagination\LengthAwarePaginator;

class SessionAdminController extends Controller
{
    private const PER_PAGE = 20;

    public function index(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'status' => ['sometimes', 'string', 'in:scheduled,live,done,cancelled'],
            'page' => ['sometimes', 'integer', 'min:1'],
        ]);

        $status = $validated['status'] ?? null;
        $page = (int) ($validated['page'] ?? $request->query('page', 1));

        $sessions = ClassSession::query()
            ->with('tutor:id,name')
            ->withCount([
                'enrollments as occupied_count' => fn ($query) => $query->active(),
            ])
            ->orderByDesc('start_time')
            ->orderByDesc('id')
            ->get()
            ->when(
                $status !== null,
                fn ($items) => $items->where('status', $status),
            )
            ->values();

        $paginator = new LengthAwarePaginator(
            $sessions->forPage($page, self::PER_PAGE)->values(),
            $sessions->count(),
            self::PER_PAGE,
            $page,
            ['path' => $request->url(), 'query' => $request->query()],
        );

        return response()->json([
            'data' => $paginator->getCollection()
                ->map(fn (ClassSession $session): array => [
                    'id' => $session->id,
                    'title' => $session->title,
                    'subject' => $session->subject,
                    'tutor_id' => $session->tutor_id,
                    'tutor_name' => $session->tutor?->name,
                    'start_time' => $session->start_time?->toIso8601String(),
                    'duration_minutes' => (int) $session->duration_minutes,
                    'status' => $session->status,
                    'quota' => (int) $session->quota,
                    'enrolled_count' => (int) $session->occupied_count,
                    'price' => (int) $session->price,
                ])
                ->values()
                ->all(),
            'meta' => [
                'status' => $status,
                'current_page' => $paginator->currentPage(),
                'per_page' => $paginator->perPage(),
                'total' => $paginator->total(),
                'last_page' => $paginator->lastPage(),
            ],
        ]);
    }
}
