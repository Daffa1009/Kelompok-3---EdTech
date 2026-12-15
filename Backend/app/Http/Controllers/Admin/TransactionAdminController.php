<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\Transaction;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class TransactionAdminController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'status' => ['sometimes', 'string', 'in:pending,paid,refund_pending,refunded,expired,cancelled'],
        ]);

        $transactions = Transaction::query()
            ->with([
                'enrollment:id,class_session_id,student_id',
                'enrollment.student:id,name',
                'enrollment.classSession:id,title,subject',
            ])
            ->when(
                isset($validated['status']),
                fn ($query) => $query->where('status', $validated['status']),
            )
            ->orderByDesc('created_at')
            ->orderByDesc('id')
            ->paginate(20)
            ->withQueryString();

        return response()->json([
            'data' => $transactions->getCollection()
                ->map(fn (Transaction $transaction): array => [
                    'id' => $transaction->id,
                    'order_id' => $transaction->order_id,
                    'amount' => (int) $transaction->amount,
                    'platform_fee' => (int) $transaction->platform_fee,
                    'status' => $transaction->status,
                    'student_name' => $transaction->enrollment?->student?->name,
                    'session_title' => $transaction->enrollment?->classSession?->title,
                    'session_subject' => $transaction->enrollment?->classSession?->subject,
                    'paid_at' => $transaction->paid_at?->toIso8601String(),
                    'created_at' => $transaction->created_at?->toIso8601String(),
                ])
                ->values()
                ->all(),
            'meta' => [
                'status' => $validated['status'] ?? null,
                'current_page' => $transactions->currentPage(),
                'per_page' => $transactions->perPage(),
                'total' => $transactions->total(),
                'last_page' => $transactions->lastPage(),
            ],
        ]);
    }
}
