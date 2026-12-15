<?php

namespace Database\Seeders;

use App\Models\ClassSession;
use App\Models\User;
use App\Models\UserSubject;
use Illuminate\Database\Seeder;

/**
 * Data demo inti: 4 akun (3 tutor + 1 siswa) dan 13 sesi.
 *
 * Dipasangkan dengan {@see TestingSeeder} (3 akun + 2 sesi testing) sehingga
 * totalnya 7 akun dan 15 sesi, lalu diperkaya oleh {@see DemoActivitySeeder}
 * (pendaftaran, pembayaran, rating, dan chat kelas live).
 *
 * Idempotent: dijalankan berulang tidak membuat duplikat. Jadwal digeser
 * relatif terhadap waktu sekarang supaya selalu ada sesi mendatang, sesi live,
 * sesi selesai, dan satu sesi yang dibatalkan.
 */
class DemoDataSeeder extends Seeder
{
    /**
     * @var list<array{
     *     key: string,
     *     email: string,
     *     name: string,
     *     bio: string,
     *     institution: string,
     *     education: string,
     *     subjects: list<string>
     * }>
     */
    private const TUTORS = [
        [
            'key' => 'raka',
            'email' => 'demo.tutor1@ajarin.test',
            'name' => 'Raka Pratama',
            'bio' => 'Alumni Teknik Informatika UI. Mengajar Matematika dan Fisika dengan pendekatan latihan soal bertahap.',
            'institution' => 'Universitas Indonesia',
            'education' => 'S1 Teknik Informatika',
            'subjects' => ['MATEMATIKA', 'FISIKA'],
        ],
        [
            'key' => 'nadia',
            'email' => 'demo.tutor2@ajarin.test',
            'name' => 'Nadia Putri',
            'bio' => 'Pengajar Bahasa Inggris dan Kimia. Suka kelas diskusi santai dengan latihan percakapan langsung.',
            'institution' => 'Universitas Gadjah Mada',
            'education' => 'S1 Pendidikan Bahasa Inggris',
            'subjects' => ['B. INGGRIS', 'KIMIA'],
        ],
        [
            'key' => 'bagas',
            'email' => 'demo.tutor3@ajarin.test',
            'name' => 'Bagas Saputra',
            'bio' => 'Software engineer yang mengajar Coding dan Matematika untuk pemula sampai tingkat olimpiade.',
            'institution' => 'Institut Teknologi Bandung',
            'education' => 'S1 Teknik Elektro',
            'subjects' => ['CODING', 'MATEMATIKA'],
        ],
    ];

    public function run(): void
    {
        $tutors = $this->seedTutors();
        $this->seedDemoStudent();
        $this->seedSessions($tutors);
    }

    /**
     * @return array<string, User>
     */
    private function seedTutors(): array
    {
        $created = [];

        foreach (self::TUTORS as $data) {
            $tutor = User::updateOrCreate(
                ['email' => $data['email']],
                [
                    'name' => $data['name'],
                    'password' => 'rahasia123',
                    'role' => User::ROLE_TUTOR,
                    'tutor_status' => User::TUTOR_APPROVED,
                    'verified_at' => now(),
                    'bio' => $data['bio'],
                    'institution' => $data['institution'],
                    'education' => $data['education'],
                ],
            );

            foreach ($data['subjects'] as $subject) {
                UserSubject::firstOrCreate([
                    'user_id' => $tutor->id,
                    'subject' => $subject,
                    'kind' => 'expertise',
                ]);
            }

            $created[$data['key']] = $tutor;
        }

        return $created;
    }

    private function seedDemoStudent(): void
    {
        $student = User::updateOrCreate(
            ['email' => 'demo.siswa1@ajarin.test'],
            [
                'name' => 'Salsabila Rahma',
                'password' => 'rahasia123',
                'role' => User::ROLE_STUDENT,
                'bio' => 'Siswa kelas 12 yang sedang mempersiapkan UTBK.',
                'institution' => 'SMAN 1 Jakarta',
                'grade_level' => 'Kelas 12',
            ],
        );

        foreach (['MATEMATIKA', 'B. INGGRIS'] as $subject) {
            UserSubject::firstOrCreate([
                'user_id' => $student->id,
                'subject' => $subject,
                'kind' => 'interest',
            ]);
        }
    }

    /**
     * @param  array<string, User>  $tutors
     */
    private function seedSessions(array $tutors): void
    {
        $sessions = [
            [
                'tutor' => 'raka',
                'title' => 'Kelas Live: Bahas Soal UTBK Matematika',
                'subject' => 'MATEMATIKA',
                'description' => 'Pembahasan soal UTBK yang sedang berlangsung. Masuk kelas untuk ikut latihan dan bertanya langsung.',
                'start_time' => fn () => now()->subMinutes(10)->setSecond(0),
                'duration_minutes' => 90,
                'quota' => 20,
                'price' => 0,
                'status' => 'scheduled',
            ],
            [
                'tutor' => 'raka',
                'title' => 'Aljabar Linear: Matriks & Vektor',
                'subject' => 'MATEMATIKA',
                'description' => 'Latihan soal matriks, determinan, dan vektor dengan pembahasan langkah demi langkah.',
                'start_time' => fn () => now()->addDays(3)->setTime(19, 0),
                'duration_minutes' => 90,
                'quota' => 10,
                'price' => 45000,
                'status' => 'scheduled',
            ],
            [
                'tutor' => 'raka',
                'title' => 'Fisika: Hukum Newton Intensif',
                'subject' => 'FISIKA',
                'description' => 'Bedah konsep gaya, percepatan, dan penerapannya dalam soal cerita.',
                'start_time' => fn () => now()->addDays(5)->setTime(16, 0),
                'duration_minutes' => 60,
                'quota' => 12,
                'price' => 35000,
                'status' => 'scheduled',
            ],
            [
                'tutor' => 'raka',
                'title' => 'Kalkulus: Limit & Turunan',
                'subject' => 'MATEMATIKA',
                'description' => 'Materi limit fungsi dan aturan turunan untuk persiapan ujian semester.',
                'start_time' => fn () => now()->subDays(3)->setTime(19, 0),
                'duration_minutes' => 90,
                'quota' => 10,
                'price' => 45000,
                'status' => 'scheduled',
            ],
            [
                'tutor' => 'raka',
                'title' => 'Fisika: Energi & Momentum',
                'subject' => 'FISIKA',
                'description' => 'Hukum kekekalan energi dan momentum dengan simulasi soal sehari-hari.',
                'start_time' => fn () => now()->subDays(8)->setTime(16, 0),
                'duration_minutes' => 90,
                'quota' => 12,
                'price' => 40000,
                'status' => 'scheduled',
            ],
            [
                'tutor' => 'nadia',
                'title' => 'English Conversation Practice',
                'subject' => 'B. INGGRIS',
                'description' => 'Latihan percakapan sehari-hari dalam kelompok kecil yang suportif.',
                'start_time' => fn () => now()->addDays(4)->setTime(18, 30),
                'duration_minutes' => 60,
                'quota' => 8,
                'price' => 30000,
                'status' => 'scheduled',
            ],
            [
                'tutor' => 'nadia',
                'title' => 'Grammar Tenses Tanpa Drama',
                'subject' => 'B. INGGRIS',
                'description' => 'Pahami 12 tenses dengan pola yang mudah diingat dan latihan singkat.',
                'start_time' => fn () => now()->addDays(6)->setTime(15, 0),
                'duration_minutes' => 75,
                'quota' => 12,
                'price' => 25000,
                'status' => 'scheduled',
            ],
            [
                'tutor' => 'nadia',
                'title' => 'Kimia Organik Dasar',
                'subject' => 'KIMIA',
                'description' => 'Gugus fungsi, tata nama, dan reaksi dasar senyawa organik.',
                'start_time' => fn () => now()->addDays(8)->setTime(9, 0),
                'duration_minutes' => 90,
                'quota' => 10,
                'price' => 40000,
                'status' => 'scheduled',
            ],
            [
                'tutor' => 'nadia',
                'title' => 'IELTS Speaking Clinic',
                'subject' => 'B. INGGRIS',
                'description' => 'Simulasi sesi speaking IELTS dengan umpan balik pronunciation dan fluency.',
                'start_time' => fn () => now()->addDays(10)->setTime(13, 0),
                'duration_minutes' => 60,
                'quota' => 6,
                'price' => 60000,
                'status' => 'scheduled',
            ],
            [
                'tutor' => 'nadia',
                'title' => 'Kimia: Stoikiometri',
                'subject' => 'KIMIA',
                'description' => 'Perhitungan mol, massa, dan volume dalam reaksi kimia.',
                'start_time' => fn () => now()->subDays(5)->setTime(9, 0),
                'duration_minutes' => 90,
                'quota' => 10,
                'price' => 35000,
                'status' => 'scheduled',
            ],
            [
                'tutor' => 'bagas',
                'title' => 'Coding Python untuk Pemula',
                'subject' => 'CODING',
                'description' => 'Mulai dari nol: variabel, percabangan, perulangan, dan proyek kecil. Gratis untuk pemula.',
                'start_time' => fn () => now()->addDays(3)->setTime(13, 0),
                'duration_minutes' => 90,
                'quota' => 15,
                'price' => 0,
                'status' => 'scheduled',
            ],
            [
                'tutor' => 'bagas',
                'title' => 'Logika Matematika & Himpunan',
                'subject' => 'MATEMATIKA',
                'description' => 'Logika proposisi, kuantor, dan operasi himpunan untuk persiapan kuliah.',
                'start_time' => fn () => now()->subDays(2)->setTime(19, 0),
                'duration_minutes' => 90,
                'quota' => 10,
                'price' => 55000,
                'status' => 'scheduled',
            ],
            [
                'tutor' => 'bagas',
                'title' => 'Web Dasar: HTML & CSS',
                'subject' => 'CODING',
                'description' => 'Membangun halaman web pertama dengan HTML dan CSS. Sesi ini dibatalkan karena tutor berhalangan.',
                'start_time' => fn () => now()->addDays(9)->setTime(19, 0),
                'duration_minutes' => 120,
                'quota' => 12,
                'price' => 50000,
                'status' => 'cancelled',
            ],
        ];

        foreach ($sessions as $session) {
            ClassSession::updateOrCreate(
                [
                    'tutor_id' => $tutors[$session['tutor']]->id,
                    'title' => $session['title'],
                ],
                [
                    'subject' => $session['subject'],
                    'description' => $session['description'],
                    'start_time' => ($session['start_time'])(),
                    'duration_minutes' => $session['duration_minutes'],
                    'quota' => $session['quota'],
                    'price' => $session['price'],
                    'status' => $session['status'],
                ],
            );
        }
    }
}
