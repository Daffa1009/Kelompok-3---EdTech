<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Services\AdminMetricsService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class DashboardController extends Controller
{
    public function __construct(private readonly AdminMetricsService $metrics) {}

    public function summary(Request $request): JsonResponse
    {
        $range = $this->range($request);

        return response()->json([
            'data' => $this->metrics->summary($range),
            'meta' => ['range' => $range],
        ]);
    }

    public function series(Request $request): JsonResponse
    {
        $range = $this->range($request);

        return response()->json([
            'data' => $this->metrics->series($range),
            'meta' => ['range' => $range],
        ]);
    }

    public function top(Request $request): JsonResponse
    {
        $range = $this->range($request);

        return response()->json([
            'data' => $this->metrics->top($range),
            'meta' => ['range' => $range],
        ]);
    }

    private function range(Request $request): string
    {
        $validated = $request->validate([
            'range' => ['sometimes', 'string', 'in:7d,30d,all'],
        ]);

        return $validated['range'] ?? '7d';
    }
}
