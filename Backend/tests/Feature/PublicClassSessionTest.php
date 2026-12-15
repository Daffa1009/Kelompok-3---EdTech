<?php

namespace Tests\Feature;

use App\Models\ClassSession;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class PublicClassSessionTest extends TestCase
{
    use RefreshDatabase;

    private function student(): User
    {
        return User::factory()->student()->create();
    }

    public function test_daftar_sesi_wajib_login(): void
    {
        $this->getJson('/api/class-sessions')
            ->assertUnauthorized()
            ->assertJsonPath('code', 'unauthenticated');
    }

    public function test_hanya_sesi_mendatang_dan_tidak_cancelled(): void
    {
        $student = $this->student();

        $upcoming = ClassSession::factory()->create([
            'start_time' => now()->addDay(),
        ]);
        ClassSession::factory()->create([
            'start_time' => now()->subDay(),
        ]);
        ClassSession::factory()->create([
            'start_time' => now()->addDay(),
            'status' => 'cancelled',
        ]);

        $this->actingAs($student, 'sanctum')
            ->getJson('/api/class-sessions')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.id', $upcoming->id);
    }

    public function test_filter_subject_tidak_peka_huruf_besar_kecil(): void
    {
        $student = $this->student();

        $math = ClassSession::factory()->create([
            'subject' => 'Matematika',
            'start_time' => now()->addDay(),
        ]);
        ClassSession::factory()->create([
            'subject' => 'Fisika',
            'start_time' => now()->addDays(2),
        ]);

        $this->actingAs($student, 'sanctum')
            ->getJson('/api/class-sessions?subject=MATEMATIKA')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.id', $math->id);
    }

    public function test_pencarian_q_mencocokkan_judul_dan_subject(): void
    {
        $student = $this->student();

        $target = ClassSession::factory()->create([
            'title' => 'Aljabar Dasar',
            'subject' => 'Matematika',
            'start_time' => now()->addDay(),
        ]);
        ClassSession::factory()->create([
            'title' => 'Fisika Kuantum',
            'subject' => 'Fisika',
            'start_time' => now()->addDays(2),
        ]);

        $this->actingAs($student, 'sanctum')
            ->getJson('/api/class-sessions?q=aljabar')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.id', $target->id);

        $this->actingAs($student, 'sanctum')
            ->getJson('/api/class-sessions?q=kuantum')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.subject', 'Fisika');
    }

    public function test_daftar_sesi_berpaginasi(): void
    {
        $student = $this->student();

        ClassSession::factory()->count(15)->create([
            'start_time' => now()->addDay(),
        ]);

        $this->actingAs($student, 'sanctum')
            ->getJson('/api/class-sessions')
            ->assertOk()
            ->assertJsonCount(12, 'data')
            ->assertJsonPath('meta.total', 15)
            ->assertJsonPath('meta.current_page', 1)
            ->assertJsonStructure(['data', 'links', 'meta']);

        $this->actingAs($student, 'sanctum')
            ->getJson('/api/class-sessions?page=2')
            ->assertOk()
            ->assertJsonCount(3, 'data')
            ->assertJsonPath('meta.current_page', 2);
    }

    public function test_sesi_sesuai_minat_diurutkan_lebih_dulu_dan_ditandai_recommended(): void
    {
        $student = $this->student();
        $student->userSubjects()->create([
            'subject' => 'MATEMATIKA',
            'kind' => 'interest',
        ]);

        $mathSoon = ClassSession::factory()->create([
            'subject' => 'Matematika',
            'start_time' => now()->addDays(2),
        ]);
        $mathLater = ClassSession::factory()->create([
            'subject' => 'MATEMATIKA',
            'start_time' => now()->addDays(3),
        ]);
        $fisika = ClassSession::factory()->create([
            'subject' => 'Fisika',
            'start_time' => now()->addDay(),
        ]);

        $this->actingAs($student, 'sanctum')
            ->getJson('/api/class-sessions')
            ->assertOk()
            ->assertJsonCount(3, 'data')
            ->assertJsonPath('data.0.id', $mathSoon->id)
            ->assertJsonPath('data.0.recommended', true)
            ->assertJsonPath('data.1.id', $mathLater->id)
            ->assertJsonPath('data.1.recommended', true)
            ->assertJsonPath('data.2.id', $fisika->id)
            ->assertJsonPath('data.2.recommended', false);
    }

    public function test_alias_mapel_lama_tetap_dikenali_sebagai_rekomendasi(): void
    {
        $student = $this->student();
        $student->userSubjects()->create([
            'subject' => 'B. INGGRIS',
            'kind' => 'interest',
        ]);

        $english = ClassSession::factory()->create([
            'subject' => 'Bahasa Inggris',
            'start_time' => now()->addDays(2),
        ]);
        ClassSession::factory()->create([
            'subject' => 'Fisika',
            'start_time' => now()->addDay(),
        ]);

        $this->actingAs($student, 'sanctum')
            ->getJson('/api/class-sessions')
            ->assertOk()
            ->assertJsonPath('data.0.id', $english->id)
            ->assertJsonPath('data.0.recommended', true);
    }

    public function test_filter_subject_tetap_bekerja_saat_ada_minat(): void
    {
        $student = $this->student();
        $student->userSubjects()->create([
            'subject' => 'MATEMATIKA',
            'kind' => 'interest',
        ]);

        ClassSession::factory()->create([
            'subject' => 'Matematika',
            'start_time' => now()->addDay(),
        ]);
        $fisika = ClassSession::factory()->create([
            'subject' => 'Fisika',
            'start_time' => now()->addDays(2),
        ]);

        $this->actingAs($student, 'sanctum')
            ->getJson('/api/class-sessions?subject=FISIKA')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.id', $fisika->id)
            ->assertJsonPath('data.0.recommended', false);
    }

    public function test_resource_memuat_data_tutor_dan_sisa_kuota(): void
    {
        $student = $this->student();
        $tutor = User::factory()->create([
            'role' => User::ROLE_TUTOR,
            'tutor_status' => User::TUTOR_APPROVED,
            'name' => 'Raka Pratama',
            'bio' => 'Pengajar matematika.',
            'institution' => 'SMA Negeri 2',
            'education' => 'S1 Matematika',
            'rating_avg' => 4.8,
            'rating_count' => 21,
        ]);
        $tutor->userSubjects()->create([
            'subject' => 'MATEMATIKA',
            'kind' => 'expertise',
        ]);

        ClassSession::factory()->create([
            'tutor_id' => $tutor->id,
            'quota' => 8,
            'start_time' => now()->addDay(),
        ]);

        $response = $this->actingAs($student, 'sanctum')
            ->getJson('/api/class-sessions')
            ->assertOk()
            ->assertJsonPath('data.0.tutor.name', 'Raka Pratama')
            ->assertJsonPath('data.0.tutor.bio', 'Pengajar matematika.')
            ->assertJsonPath('data.0.tutor.institution', 'SMA Negeri 2')
            ->assertJsonPath('data.0.tutor.education', 'S1 Matematika')
            ->assertJsonPath('data.0.tutor.expertise_subjects', ['MATEMATIKA'])
            ->assertJsonPath('data.0.tutor.rating_avg', 4.8)
            ->assertJsonPath('data.0.tutor.rating_count', 21)
            ->assertJsonPath('data.0.sisa_kuota', 8)
            ->assertJsonPath('data.0.enrolled_count', 0);

        $this->assertArrayNotHasKey('email', $response->json('data.0.tutor'));
    }
}
