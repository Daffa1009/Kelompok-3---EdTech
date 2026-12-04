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
        return User::factory()->create(['is_tutor' => false]);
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

    public function test_resource_memuat_data_tutor_dan_sisa_kuota(): void
    {
        $student = $this->student();
        $tutor = User::factory()->create([
            'is_tutor' => true,
            'name' => 'Raka Pratama',
            'bio' => 'Pengajar matematika.',
            'rating_avg' => 4.8,
            'rating_count' => 21,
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
            ->assertJsonPath('data.0.tutor.rating_avg', 4.8)
            ->assertJsonPath('data.0.tutor.rating_count', 21)
            ->assertJsonPath('data.0.sisa_kuota', 8)
            ->assertJsonPath('data.0.enrolled_count', 0);

        $this->assertArrayNotHasKey('email', $response->json('data.0.tutor'));
    }
}
