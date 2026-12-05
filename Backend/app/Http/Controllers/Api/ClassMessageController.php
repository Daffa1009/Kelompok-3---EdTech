<?php

namespace App\Http\Controllers\Api;

use App\Exceptions\ApiException;
use App\Http\Controllers\Controller;
use App\Http\Resources\ClassMessageResource;
use App\Models\ClassMessage;
use App\Models\ClassSession;
use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class ClassMessageController extends Controller
{
    /**
     * Pesan chat baru dan daftar tangan yang masih terangkat.
     */
    public function index(Request $request, ClassSession $classSession): JsonResponse
    {
        $this->ensureCanInteract($classSession, $request->user());

        $afterId = max(0, (int) $request->query('after_id', 0));

        $messages = ClassMessage::query()
            ->with('user:id,name,avatar_path,updated_at')
            ->where('class_session_id', $classSession->id)
            ->where('type', 'chat')
            ->where('id', '>', $afterId)
            ->orderBy('id')
            ->limit(200)
            ->get();

        return response()->json([
            'data' => [
                'messages' => ClassMessageResource::collection($messages)->resolve(),
                'raised_hands' => $this->raisedHandIds($classSession),
                // ID chat terakhir yang ikut dikirim. Hand event tidak
                // menggeser cursor karena hanya chat yang dipaginasi.
                'latest_id' => $messages->last()?->id ?? $afterId,
            ],
        ]);
    }

    /**
     * Kirim pesan chat.
     */
    public function store(Request $request, ClassSession $classSession): JsonResponse
    {
        $user = $request->user();
        $this->ensureCanInteract($classSession, $user);

        $validated = $request->validate([
            'body' => ['required', 'string', 'max:200'],
        ]);

        $body = trim($validated['body']);

        if ($body === '') {
            throw new ApiException(
                'Pesan tidak boleh kosong.',
                'invalid_message',
                422,
            );
        }

        $message = ClassMessage::query()->create([
            'class_session_id' => $classSession->id,
            'user_id' => $user->id,
            'type' => 'chat',
            'body' => $body,
        ]);

        $message->load('user:id,name,avatar_path,updated_at');

        return response()->json([
            'data' => (new ClassMessageResource($message))->resolve(),
        ], 201);
    }

    /**
     * Set status tangan secara eksplisit dan idempotent.
     */
    public function hand(Request $request, ClassSession $classSession): JsonResponse
    {
        $user = $request->user();
        $this->ensureCanInteract($classSession, $user);

        $validated = $request->validate([
            'raised' => ['required', 'boolean'],
        ]);

        $raised = (bool) $validated['raised'];
        $type = $raised ? 'hand_raise' : 'hand_lower';

        $latest = ClassMessage::query()
            ->where('class_session_id', $classSession->id)
            ->where('user_id', $user->id)
            ->whereIn('type', ['hand_raise', 'hand_lower'])
            ->latest('id')
            ->first();

        if ($latest?->type !== $type) {
            ClassMessage::query()->create([
                'class_session_id' => $classSession->id,
                'user_id' => $user->id,
                'type' => $type,
                'body' => null,
            ]);
        }

        return response()->json([
            'data' => [
                'raised' => $raised,
                'raised_hands' => $this->raisedHandIds($classSession),
            ],
        ]);
    }

    /**
     * Akses sama dengan video-token: tutor pemilik atau siswa confirmed,
     * di dalam [mulai - 10 menit, selesai + 15 menit].
     */
    private function ensureCanInteract(ClassSession $classSession, User $user): void
    {
        if ($classSession->storedStatus() === 'cancelled') {
            throw new ApiException(
                'Sesi ini sudah dibatalkan.',
                'session_cancelled',
                403,
            );
        }

        $isTutor = $classSession->tutor_id === $user->id;

        if (! $isTutor) {
            $isConfirmed = $classSession->enrollments()
                ->where('student_id', $user->id)
                ->where('status', 'confirmed')
                ->exists();

            if (! $isConfirmed) {
                throw new ApiException(
                    'Kamu belum terdaftar di sesi ini.',
                    'not_enrolled',
                    403,
                );
            }
        }

        $windowStart = $classSession->start_time->copy()->subMinutes(10);
        $windowEnd = $classSession->start_time
            ->copy()
            ->addMinutes($classSession->duration_minutes + 15);

        $now = now();

        if ($now->lt($windowStart) || $now->gt($windowEnd)) {
            throw new ApiException(
                'Interaksi kelas hanya bisa diakses mulai 10 menit sebelum '
                    .'jadwal sampai 15 menit setelah sesi berakhir.',
                'live_window_closed',
                403,
            );
        }
    }

    /**
     * @return list<int>
     */
    private function raisedHandIds(ClassSession $classSession): array
    {
        $events = ClassMessage::query()
            ->where('class_session_id', $classSession->id)
            ->whereIn('type', ['hand_raise', 'hand_lower'])
            ->orderBy('id')
            ->get(['user_id', 'type']);

        $raised = [];

        foreach ($events as $event) {
            if ($event->type === 'hand_raise') {
                $raised[$event->user_id] = true;
            } else {
                unset($raised[$event->user_id]);
            }
        }

        return array_map('intval', array_keys($raised));
    }
}
