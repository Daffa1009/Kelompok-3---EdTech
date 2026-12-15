<?php

namespace Database\Seeders;

use App\Models\ClassMessage;
use App\Models\ClassSession;
use App\Models\Enrollment;
use App\Models\Review;
use App\Models\Transaction;
use App\Models\User;
use Illuminate\Database\Seeder;
use Illuminate\Support\Collection;

/**
 * Memperkaya data demo dengan aktivitas nyata: pendaftaran siswa, transaksi
 * pembayaran, rating, dan chat di kelas live.
 *
 * Dijalankan setelah {@see DemoDataSeeder} dan {@see TestingSeeder} karena
 * memakai akun dari keduanya. Idempotent: aman dijalankan berulang.
 */
class DemoActivitySeeder extends Seeder
{
    /**
     * Rencana pendaftaran per judul sesi.
     *
     * @var array<string, array<string, 'confirmed'|'pending_payment'|'cancelled'>>
     */
    private const ENROLLMENTS = [
        'Kelas Live: Bahas Soal UTBK Matematika' => [
            'demo.siswa1@ajarin.test' => 'confirmed',
        ],
        'Aljabar Linear: Matriks & Vektor' => [
            'demo.siswa1@ajarin.test' => 'confirmed',
        ],
        'Fisika: Hukum Newton Intensif' => [
            'siswa@ajarin.test' => 'confirmed',
        ],
        'English Conversation Practice' => [
            'demo.siswa1@ajarin.test' => 'confirmed',
        ],
        'Grammar Tenses Tanpa Drama' => [
            'siswa2@ajarin.test' => 'pending_payment',
        ],
        'Kimia Organik Dasar' => [
            'siswa@ajarin.test' => 'confirmed',
        ],
        'IELTS Speaking Clinic' => [
            'demo.siswa1@ajarin.test' => 'confirmed',
        ],
        'Coding Python untuk Pemula' => [
            'demo.siswa1@ajarin.test' => 'confirmed',
            'siswa@ajarin.test' => 'confirmed',
            'siswa2@ajarin.test' => 'confirmed',
        ],
        'Kalkulus: Limit & Turunan' => [
            'demo.siswa1@ajarin.test' => 'confirmed',
            'siswa@ajarin.test' => 'confirmed',
            'siswa2@ajarin.test' => 'confirmed',
        ],
        'Fisika: Energi & Momentum' => [
            'demo.siswa1@ajarin.test' => 'confirmed',
            'siswa@ajarin.test' => 'confirmed',
            'siswa2@ajarin.test' => 'confirmed',
        ],
        'Kimia: Stoikiometri' => [
            'demo.siswa1@ajarin.test' => 'confirmed',
            'siswa@ajarin.test' => 'confirmed',
            'siswa2@ajarin.test' => 'confirmed',
        ],
        'Logika Matematika & Himpunan' => [
            'demo.siswa1@ajarin.test' => 'confirmed',
            'siswa@ajarin.test' => 'confirmed',
            'siswa2@ajarin.test' => 'confirmed',
        ],
        'Web Dasar: HTML & CSS' => [
            'demo.siswa1@ajarin.test' => 'cancelled',
        ],
    ];

    /**
     * Rating hanya dibuat untuk sesi yang sudah selesai. Satu siswa sengaja
     * tidak memberi rating agar tombol "Beri Rating" ikut terlihat di UI.
     *
     * @var array<string, array<string, array{rating: int, comment: string}>>
     */
    private const REVIEWS = [
        'Kalkulus: Limit & Turunan' => [
            'demo.siswa1@ajarin.test' => [
                'rating' => 5,
                'comment' => 'Penjelasannya runtut dan contoh soalnya banyak. Sekarang limit jadi jauh lebih masuk akal!',
            ],
            'siswa@ajarin.test' => [
                'rating' => 4,
                'comment' => 'Enak diikuti, tapi sesi terasa agak cepat di bagian turunan rantai.',
            ],
            'siswa2@ajarin.test' => [
                'rating' => 5,
                'comment' => 'Tutor sabar menjawab pertanyaan dan latihan soalnya menantang.',
            ],
        ],
        'Fisika: Energi & Momentum' => [
            'demo.siswa1@ajarin.test' => [
                'rating' => 4,
                'comment' => 'Simulasinya membantu banget buat memahami energi kinetik.',
            ],
            'siswa@ajarin.test' => [
                'rating' => 5,
                'comment' => 'Materi momentum dijelaskan dengan analogi yang mudah diingat.',
            ],
            'siswa2@ajarin.test' => [
                'rating' => 4,
                'comment' => 'Sesi interaktif dan soal latihannya relevan dengan ujian.',
            ],
        ],
        'Kimia: Stoikiometri' => [
            'siswa@ajarin.test' => [
                'rating' => 5,
                'comment' => 'Cara menghitung mol jadi sederhana setelah dipecah langkah per langkah.',
            ],
            'siswa2@ajarin.test' => [
                'rating' => 4,
                'comment' => 'Materinya padat, tapi rangkuman di akhir kelas sangat membantu.',
            ],
        ],
        'Logika Matematika & Himpunan' => [
            'demo.siswa1@ajarin.test' => [
                'rating' => 5,
                'comment' => 'Penjelasan logika proposisi paling jelas yang pernah saya ikuti.',
            ],
            'siswa@ajarin.test' => [
                'rating' => 4,
                'comment' => 'Latihan himpunannya bagus, meski waktu untuk tanya jawab kurang.',
            ],
            'siswa2@ajarin.test' => [
                'rating' => 5,
                'comment' => 'Tutor mengaitkan materi dengan contoh kuliah, jadi terasa relevan.',
            ],
        ],
    ];

    /**
     * Chat di sesi live demo supaya panel obrolan kelas tidak kosong.
     *
     * @var list<array{email: string, body: string, minutes_ago: int}>
     */
    private const LIVE_CHAT = [
        [
            'email' => 'demo.siswa1@ajarin.test',
            'body' => 'Halo kak, saya sudah masuk kelas.',
            'minutes_ago' => 8,
        ],
        [
            'email' => 'demo.tutor1@ajarin.test',
            'body' => 'Halo Salsabila, selamat datang! Kita mulai dengan pembahasan soal nomor 1 ya.',
            'minutes_ago' => 7,
        ],
        [
            'email' => 'demo.siswa1@ajarin.test',
            'body' => 'Siap kak. Soal nomor 2 boleh dijelaskan ulang nanti?',
            'minutes_ago' => 5,
        ],
        [
            'email' => 'demo.tutor1@ajarin.test',
            'body' => 'Boleh, nanti kita bahas setelah nomor 3. Catat dulu poin pentingnya.',
            'minutes_ago' => 4,
        ],
    ];

    public function run(): void
    {
        $students = User::query()
            ->whereIn('email', [
                'demo.siswa1@ajarin.test',
                'siswa@ajarin.test',
                'siswa2@ajarin.test',
            ])
            ->get()
            ->keyBy('email');

        $sessions = ClassSession::query()
            ->whereIn('title', array_keys(self::ENROLLMENTS))
            ->get()
            ->keyBy('title');

        foreach (self::ENROLLMENTS as $title => $plan) {
            $session = $sessions->get($title);

            if ($session === null) {
                continue;
            }

            foreach ($plan as $email => $status) {
                $student = $students->get($email);

                if ($student === null) {
                    continue;
                }

                $this->seedEnrollment($session, $student, $status);
            }
        }

        $this->seedReviews($sessions, $students);
        $this->refreshTutorRatings();
        $this->seedLiveChat($students);
    }

    private function seedEnrollment(ClassSession $session, User $student, string $status): void
    {
        $isDone = $session->status === 'done';

        $enrollment = Enrollment::updateOrCreate(
            [
                'class_session_id' => $session->id,
                'student_id' => $student->id,
            ],
            [
                'status' => $status,
                'expires_at' => $status === 'pending_payment'
                    ? now()->addMinutes(12)
                    : null,
                'joined_at' => $status === 'confirmed' && $isDone
                    ? $session->start_time->copy()->addMinutes(5)
                    : null,
            ],
        );

        $this->syncTransaction($session, $enrollment, $status);
    }

    private function syncTransaction(
        ClassSession $session,
        Enrollment $enrollment,
        string $status,
    ): void {
        if ($status === 'confirmed' && (int) $session->price === 0) {
            return;
        }

        $transactionStatus = match ($status) {
            'confirmed' => 'paid',
            'pending_payment' => 'pending',
            default => 'refund_pending',
        };

        $isPending = $transactionStatus === 'pending';
        $amount = (int) $session->price;

        Transaction::updateOrCreate(
            ['order_id' => 'AJR-DEMO-'.$enrollment->id],
            [
                'enrollment_id' => $enrollment->id,
                'amount' => $amount,
                'platform_fee' => (int) round($amount * 0.15),
                'snap_token' => $isPending ? 'demo-snap-'.$enrollment->id : null,
                'redirect_url' => $isPending
                    ? 'https://app.sandbox.midtrans.com/snap/v2/vtweb/demo-'.$enrollment->id
                    : null,
                'payment_provider' => 'midtrans',
                'status' => $transactionStatus,
                'paid_at' => $isPending
                    ? null
                    : $session->start_time->copy()->subDay(),
                'raw_notification' => null,
            ],
        );
    }

    /**
     * @param  Collection<string, ClassSession>  $sessions
     * @param  Collection<string, User>  $students
     */
    private function seedReviews(Collection $sessions, Collection $students): void
    {
        foreach (self::REVIEWS as $title => $plan) {
            $session = $sessions->get($title);

            if ($session === null) {
                continue;
            }

            foreach ($plan as $email => $review) {
                $student = $students->get($email);

                if ($student === null) {
                    continue;
                }

                Review::updateOrCreate(
                    [
                        'class_session_id' => $session->id,
                        'student_id' => $student->id,
                    ],
                    [
                        'rating' => $review['rating'],
                        'comment' => $review['comment'],
                    ],
                );
            }
        }
    }

    private function refreshTutorRatings(): void
    {
        User::query()
            ->where('role', User::ROLE_TUTOR)
            ->each(function (User $tutor): void {
                $stats = Review::query()
                    ->join(
                        'class_sessions',
                        'class_sessions.id',
                        '=',
                        'reviews.class_session_id',
                    )
                    ->where('class_sessions.tutor_id', $tutor->id)
                    ->selectRaw('COUNT(*) as total, AVG(reviews.rating) as average')
                    ->first();

                $tutor->forceFill([
                    'rating_avg' => round((float) ($stats->average ?? 0), 2),
                    'rating_count' => (int) ($stats->total ?? 0),
                ])->save();
            });
    }

    /**
     * @param  Collection<string, User>  $students
     */
    private function seedLiveChat(Collection $students): void
    {
        $tutor = User::query()
            ->where('email', 'demo.tutor1@ajarin.test')
            ->first();

        $session = ClassSession::query()
            ->where('title', 'Kelas Live: Bahas Soal UTBK Matematika')
            ->first();

        if ($tutor === null || $session === null) {
            return;
        }

        $participants = [
            'demo.tutor1@ajarin.test' => $tutor,
            'demo.siswa1@ajarin.test' => $students->get('demo.siswa1@ajarin.test'),
        ];

        foreach (self::LIVE_CHAT as $chat) {
            $user = $participants[$chat['email']] ?? null;

            if ($user === null) {
                continue;
            }

            $message = ClassMessage::query()->firstOrCreate([
                'class_session_id' => $session->id,
                'user_id' => $user->id,
                'type' => 'chat',
                'body' => $chat['body'],
            ]);

            $message->forceFill([
                'created_at' => now()->subMinutes($chat['minutes_ago']),
            ])->save();
        }
    }
}
