<?php

namespace Database\Seeders;

use App\Models\ClassSession;
use App\Models\User;
use Illuminate\Database\Seeder;

/**
 * Data demo lokal: 2 tutor + sesi lintas mapel.
 *
 * Idempotent: dijalankan berulang tidak membuat duplikat. Jadwal digeser
 * relatif terhadap waktu sekarang supaya selalu tampil sebagai sesi mendatang.
 */
class DemoDataSeeder extends Seeder
{
    public function run(): void
    {
        $tutors = [
            [
                'email' => 'demo.tutor1@ajarin.test',
                'name' => 'Raka Pratama',
                'bio' => 'Alumni Teknik Informatika, pengajar Matematika & Coding.',
                'rating_avg' => 4.9,
                'rating_count' => 128,
            ],
            [
                'email' => 'demo.tutor2@ajarin.test',
                'name' => 'Nadia Putri',
                'bio' => 'Pengajar Bahasa Inggris & Sains dengan metode diskusi santai.',
                'rating_avg' => 4.7,
                'rating_count' => 86,
            ],
        ];

        $createdTutors = [];

        foreach ($tutors as $data) {
            $tutor = User::updateOrCreate(
                ['email' => $data['email']],
                [
                    'name' => $data['name'],
                    'password' => 'rahasia123',
                    'is_tutor' => true,
                    'bio' => $data['bio'],
                ],
            );

            $tutor->forceFill([
                'rating_avg' => $data['rating_avg'],
                'rating_count' => $data['rating_count'],
            ])->save();

            $createdTutors[] = $tutor;
        }

        $sessions = [
            [
                'tutor' => 0,
                'title' => 'Aljabar Linear: Matriks & Vektor',
                'subject' => 'Matematika',
                'description' => 'Latihan soal matriks, determinan, dan vektor dengan pembahasan langkah demi langkah.',
                'start_time' => now()->addDays(1)->setTime(19, 0),
                'duration_minutes' => 90,
                'quota' => 10,
                'price' => 45000,
            ],
            [
                'tutor' => 0,
                'title' => 'Fisika: Hukum Newton Intensif',
                'subject' => 'Fisika',
                'description' => 'Bedah konsep gaya, percepatan, dan penerapannya dalam soal cerita.',
                'start_time' => now()->addDays(2)->setTime(16, 0),
                'duration_minutes' => 60,
                'quota' => 12,
                'price' => 35000,
            ],
            [
                'tutor' => 0,
                'title' => 'Persiapan UTBK Matematika',
                'subject' => 'Matematika',
                'description' => 'Strategi mengerjakan soal UTBK dengan waktu terbatas.',
                'start_time' => now()->addDays(4)->setTime(10, 0),
                'duration_minutes' => 120,
                'quota' => 20,
                'price' => 75000,
            ],
            [
                'tutor' => 0,
                'title' => 'Coding Python untuk Pemula',
                'subject' => 'Coding',
                'description' => 'Mulai dari nol: variabel, percabangan, perulangan, dan proyek kecil.',
                'start_time' => now()->addDays(6)->setTime(13, 0),
                'duration_minutes' => 90,
                'quota' => 15,
                'price' => 0,
            ],
            [
                'tutor' => 1,
                'title' => 'English Conversation Practice',
                'subject' => 'B. Inggris',
                'description' => 'Latihan percakapan sehari-hari dalam kelompok kecil yang suportif.',
                'start_time' => now()->addDays(1)->setTime(18, 30),
                'duration_minutes' => 60,
                'quota' => 8,
                'price' => 30000,
            ],
            [
                'tutor' => 1,
                'title' => 'Grammar Tenses Tanpa Drama',
                'subject' => 'B. Inggris',
                'description' => 'Pahami 12 tenses dengan pola yang mudah diingat.',
                'start_time' => now()->addDays(3)->setTime(15, 0),
                'duration_minutes' => 75,
                'quota' => 12,
                'price' => 25000,
            ],
            [
                'tutor' => 1,
                'title' => 'Kimia Organik Dasar',
                'subject' => 'Kimia',
                'description' => 'Gugus fungsi, tata nama, dan reaksi dasar senyawa organik.',
                'start_time' => now()->addDays(5)->setTime(9, 0),
                'duration_minutes' => 90,
                'quota' => 10,
                'price' => 40000,
            ],
            [
                'tutor' => 1,
                'title' => 'Biologi Sel & Genetika',
                'subject' => 'Biologi',
                'description' => 'Struktur sel, pembelahan, dan dasar pewarisan sifat.',
                'start_time' => now()->addDays(7)->setTime(14, 0),
                'duration_minutes' => 90,
                'quota' => 15,
                'price' => 0,
            ],
        ];

        foreach ($sessions as $session) {
            $tutor = $createdTutors[$session['tutor']];

            ClassSession::updateOrCreate(
                [
                    'tutor_id' => $tutor->id,
                    'title' => $session['title'],
                ],
                [
                    'subject' => $session['subject'],
                    'description' => $session['description'],
                    'start_time' => $session['start_time'],
                    'duration_minutes' => $session['duration_minutes'],
                    'quota' => $session['quota'],
                    'price' => $session['price'],
                    'status' => 'scheduled',
                ],
            );
        }
    }
}
