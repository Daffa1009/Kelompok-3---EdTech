<?php

namespace Database\Seeders;

use App\Models\ClassSession;
use App\Models\Enrollment;
use App\Models\Review;
use App\Models\User;
use Illuminate\Database\Seeder;

/**
 * Akun & sesi khusus pengujian.
 *
 * Idempotent: aman dijalankan berulang. Setiap kali dijalankan, jadwal sesi
 * digeser relatif terhadap waktu sekarang dan review pada sesi testing
 * dibersihkan agar skenario rating bisa dicoba ulang.
 */
class TestingSeeder extends Seeder
{
    public function run(): void
    {
        $tutor = User::updateOrCreate(
            ['email' => 'tutor@ajarin.test'],
            [
                'name' => 'Tutor Testing',
                'password' => 'password123',
                'role' => User::ROLE_TUTOR,
                'tutor_status' => User::TUTOR_APPROVED,
                'verified_at' => now(),
                'bio' => 'Akun tutor untuk pengujian kelas live dan rating.',
            ],
        );

        $student = User::updateOrCreate(
            ['email' => 'siswa@ajarin.test'],
            [
                'name' => 'Siswa Testing',
                'password' => 'password123',
                'role' => User::ROLE_STUDENT,
                'bio' => 'Akun siswa untuk pengujian kelas live dan rating.',
            ],
        );

        $otherStudent = User::updateOrCreate(
            ['email' => 'siswa2@ajarin.test'],
            [
                'name' => 'Siswa Belum Terdaftar',
                'password' => 'password123',
                'role' => User::ROLE_STUDENT,
                'bio' => 'Akun untuk menguji penolakan non-peserta.',
            ],
        );

        $liveSession = ClassSession::updateOrCreate(
            [
                'tutor_id' => $tutor->id,
                'title' => 'Sesi Live Sekarang (Testing)',
            ],
            [
                'subject' => 'Matematika',
                'description' => 'Sesi yang selalu berada di jendela live untuk menguji video call.',
                'start_time' => now()->subMinutes(5),
                'duration_minutes' => 60,
                'quota' => 10,
                'price' => 0,
                'status' => 'scheduled',
            ],
        );

        $doneSession = ClassSession::updateOrCreate(
            [
                'tutor_id' => $tutor->id,
                'title' => 'Sesi Selesai untuk Rating (Testing)',
            ],
            [
                'subject' => 'Matematika',
                'description' => 'Sesi yang sudah selesai untuk menguji pengiriman rating.',
                'start_time' => now()->subHours(2),
                'duration_minutes' => 60,
                'quota' => 10,
                'price' => 0,
                'status' => 'scheduled',
            ],
        );

        // Reset skenario rating agar pengujian bisa diulang dari awal.
        Review::query()
            ->whereIn('class_session_id', [$liveSession->id, $doneSession->id])
            ->delete();

        $tutor->forceFill([
            'rating_avg' => 0,
            'rating_count' => 0,
        ])->save();

        foreach ([$liveSession, $doneSession] as $session) {
            Enrollment::updateOrCreate(
                [
                    'class_session_id' => $session->id,
                    'student_id' => $student->id,
                ],
                [
                    'status' => 'confirmed',
                    'expires_at' => null,
                ],
            );

            // Pastikan siswa2 TIDAK terdaftar (dipakai untuk uji 403).
            Enrollment::query()
                ->where('class_session_id', $session->id)
                ->where('student_id', $otherStudent->id)
                ->delete();
        }
    }
}
