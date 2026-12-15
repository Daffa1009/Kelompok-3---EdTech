<?php

namespace App\Services;

use App\Models\ClassSession;
use App\Models\Enrollment;
use App\Models\Review;
use App\Models\Transaction;
use App\Models\User;
use App\Support\Subjects;
use Carbon\Carbon;
use Carbon\CarbonPeriod;
use Illuminate\Support\Collection;

class AdminMetricsService
{
    public function rangeStart(string $range): ?Carbon
    {
        return match ($range) {
            '7d' => now()->subDays(6)->startOfDay(),
            '30d' => now()->subDays(29)->startOfDay(),
            default => null,
        };
    }

    /**
     * @return array<string, mixed>
     */
    public function summary(string $range): array
    {
        $start = $this->rangeStart($range);

        $sessions = ClassSession::query()
            ->when($start, fn ($query) => $query->where('start_time', '>=', $start))
            ->get(['id', 'status', 'start_time', 'duration_minutes', 'quota']);

        $sessionCounts = [
            'terjadwal' => 0,
            'berlangsung' => 0,
            'selesai' => 0,
            'dibatalkan' => 0,
        ];

        foreach ($sessions as $session) {
            $status = $session->status;
            $key = match ($status) {
                'cancelled' => 'dibatalkan',
                'live' => 'berlangsung',
                'done' => 'selesai',
                default => 'terjadwal',
            };
            $sessionCounts[$key]++;
        }

        $doneSessions = $sessions->filter(fn (ClassSession $session) => $session->status === 'done');

        $confirmedBySession = Enrollment::query()
            ->whereIn('class_session_id', $doneSessions->pluck('id'))
            ->where('status', 'confirmed')
            ->selectRaw('class_session_id, COUNT(*) as total')
            ->groupBy('class_session_id')
            ->pluck('total', 'class_session_id');

        $occupancy = $doneSessions
            ->map(function (ClassSession $session) use ($confirmedBySession): float {
                $quota = max(1, (int) $session->quota);

                return min(1, ((int) ($confirmedBySession[$session->id] ?? 0)) / $quota);
            })
            ->avg() ?? 0;

        $transactions = Transaction::query()
            ->when($start, fn ($query) => $query->where('created_at', '>=', $start))
            ->get(['amount', 'platform_fee', 'status']);

        $paid = $transactions->where('status', 'paid');
        $refunded = $transactions->where('status', 'refunded');
        $refundPending = $transactions->where('status', 'refund_pending');

        $gross = (int) $paid->sum('amount') - (int) $refunded->sum('amount');
        $commission = (int) $paid->sum('platform_fee');

        $confirmedEnrollments = Enrollment::query()
            ->where('status', 'confirmed')
            ->when($start, fn ($query) => $query->where('created_at', '>=', $start))
            ->count();

        return [
            'pengguna' => [
                'siswa' => User::query()->where('role', User::ROLE_STUDENT)->count(),
                'tutor_approved' => User::query()
                    ->where('role', User::ROLE_TUTOR)
                    ->where('tutor_status', User::TUTOR_APPROVED)
                    ->count(),
                'tutor_pending' => User::query()
                    ->where('role', User::ROLE_TUTOR)
                    ->where('tutor_status', User::TUTOR_PENDING)
                    ->count(),
                'tutor_rejected' => User::query()
                    ->where('role', User::ROLE_TUTOR)
                    ->where('tutor_status', User::TUTOR_REJECTED)
                    ->count(),
                'total' => User::query()->count(),
            ],
            'sesi' => $sessionCounts,
            'sesi_terlaksana' => $sessionCounts['selesai'],
            'pendaftaran_confirmed' => $confirmedEnrollments,
            'rata_rata_isi_kursi' => round($occupancy * 100, 1),
            'rating_rata_rata' => round((float) Review::query()->avg('rating'), 2),
            'transaksi_paid' => $paid->count(),
            'pendapatan_kotor' => $gross,
            'komisi_platform' => $commission,
            'bagian_tutor' => $gross - $commission,
            'refund_pending' => [
                'jumlah' => $refundPending->count(),
                'nilai' => (int) $refundPending->sum('amount'),
            ],
            'tutor_menunggu_verifikasi' => User::query()
                ->where('role', User::ROLE_TUTOR)
                ->where('tutor_status', User::TUTOR_PENDING)
                ->count(),
        ];
    }

    /**
     * @return list<array{date: string, pendapatan: int, sesi_selesai: int}>
     */
    public function series(string $range): array
    {
        $start = $this->rangeStart($range);

        if ($start === null) {
            $earliestTransaction = Transaction::query()
                ->whereIn('status', ['paid', 'refunded'])
                ->min('paid_at');
            $earliestSession = ClassSession::query()
                ->where('status', '!=', 'cancelled')
                ->min('start_time');

            $candidates = array_filter([$earliestTransaction, $earliestSession]);
            $start = $candidates === []
                ? now()->startOfDay()
                : Carbon::parse(min($candidates))->startOfDay();
        }

        $end = now()->startOfDay();

        $revenue = Transaction::query()
            ->where('status', 'paid')
            ->whereNotNull('paid_at')
            ->whereBetween('paid_at', [$start, now()])
            ->get(['amount', 'paid_at'])
            ->groupBy(fn (Transaction $transaction) => $transaction->paid_at->toDateString())
            ->map(fn (Collection $items) => (int) $items->sum('amount'));

        $completed = ClassSession::query()
            ->where('status', '!=', 'cancelled')
            ->where('start_time', '>=', $start)
            ->where('start_time', '<=', now())
            ->get(['id', 'start_time', 'duration_minutes'])
            ->filter(fn (ClassSession $session) => $session->status === 'done')
            ->groupBy(fn (ClassSession $session) => $session->start_time->toDateString())
            ->map(fn (Collection $items) => $items->count());

        $rows = [];

        foreach (CarbonPeriod::create($start, '1 day', $end) as $date) {
            $key = $date->toDateString();
            $rows[] = [
                'date' => $key,
                'pendapatan' => (int) ($revenue[$key] ?? 0),
                'sesi_selesai' => (int) ($completed[$key] ?? 0),
            ];
        }

        return $rows;
    }

    /**
     * @return array{tutors: list<array<string, mixed>>, subjects: list<array<string, mixed>>}
     */
    public function top(string $range): array
    {
        $start = $this->rangeStart($range);

        $sessions = ClassSession::query()
            ->where('status', '!=', 'cancelled')
            ->when($start, fn ($query) => $query->where('start_time', '>=', $start))
            ->get(['id', 'tutor_id', 'subject', 'status', 'start_time', 'duration_minutes'])
            ->filter(fn (ClassSession $session) => $session->status === 'done');

        $counts = $sessions->countBy('tutor_id');

        $tutors = User::query()
            ->whereIn('id', $counts->keys())
            ->where('role', User::ROLE_TUTOR)
            ->orderByDesc('rating_avg')
            ->get()
            ->map(fn (User $tutor): array => [
                'id' => $tutor->id,
                'name' => $tutor->name,
                'institution' => $tutor->institution,
                'sessions_completed' => (int) ($counts[$tutor->id] ?? 0),
                'rating_avg' => (float) $tutor->rating_avg,
                'rating_count' => (int) $tutor->rating_count,
            ])
            ->sortBy([
                fn (array $a, array $b) => $b['sessions_completed'] <=> $a['sessions_completed'],
                fn (array $a, array $b) => $b['rating_avg'] <=> $a['rating_avg'],
            ])
            ->take(5)
            ->values()
            ->all();

        $subjectCounts = Enrollment::query()
            ->join('class_sessions', 'class_sessions.id', '=', 'enrollments.class_session_id')
            ->where('enrollments.status', 'confirmed')
            ->when($start, fn ($query) => $query->where('class_sessions.start_time', '>=', $start))
            ->selectRaw('class_sessions.subject as subject, COUNT(*) as total')
            ->groupBy('class_sessions.subject')
            ->pluck('total', 'subject');

        $subjects = collect($subjectCounts)
            ->map(fn ($total, $subject): array => [
                'subject' => Subjects::canonical((string) $subject) ?? (string) $subject,
                'enrollments' => (int) $total,
            ])
            ->groupBy('subject')
            ->map(fn (Collection $items, string $subject): array => [
                'subject' => $subject,
                'enrollments' => (int) $items->sum('enrollments'),
            ])
            ->sortByDesc('enrollments')
            ->take(5)
            ->values()
            ->all();

        return [
            'tutors' => $tutors,
            'subjects' => $subjects,
        ];
    }
}
