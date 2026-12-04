<?php

namespace Tests\Feature;

use App\Models\ClassSession;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Tests\TestCase;

class ClassSessionTest extends TestCase
{
    use RefreshDatabase;

    /**
     * @param  array<string, mixed>  $attributes
     */
    private function tutor(array $attributes = []): User
    {
        return User::factory()->create(array_merge(['is_tutor' => true], $attributes));
    }

    /**
     * @return array<string, mixed>
     */
    private function payload(array $overrides = []): array
    {
        return array_merge([
            'title' => 'Belajar Aljabar Dasar',
            'subject' => 'Matematika',
            'description' => 'Persiapan ulangan.',
            'start_time' => now()->addDays(2)->toIso8601String(),
            'duration_minutes' => 60,
            'quota' => 10,
            'price' => 0,
        ], $overrides);
    }

    public function test_non_tutor_tidak_boleh_membuat_sesi(): void
    {
        $student = User::factory()->create(['is_tutor' => false]);

        $this->actingAs($student, 'sanctum')
            ->postJson('/api/class-sessions', $this->payload())
            ->assertForbidden()
            ->assertJsonPath('code', 'forbidden');
    }

    public function test_tutor_membuat_sesi_dengan_status_scheduled(): void
    {
        $tutor = $this->tutor();

        $this->actingAs($tutor, 'sanctum')
            ->postJson('/api/class-sessions', $this->payload())
            ->assertCreated()
            ->assertJsonPath('data.tutor_id', $tutor->id)
            ->assertJsonPath('data.title', 'Belajar Aljabar Dasar')
            ->assertJsonPath('data.status', 'scheduled')
            ->assertJsonPath('data.price', 0);

        $this->assertDatabaseHas('class_sessions', [
            'tutor_id' => $tutor->id,
            'title' => 'Belajar Aljabar Dasar',
            'status' => 'scheduled',
        ]);
    }

    public function test_validasi_waktu_kuota_dan_harga(): void
    {
        $tutor = $this->tutor();

        $this->actingAs($tutor, 'sanctum')
            ->postJson('/api/class-sessions', $this->payload([
                'start_time' => now()->subHour()->toIso8601String(),
            ]))
            ->assertStatus(422)
            ->assertJsonPath('errors.start_time.0', 'Waktu sesi harus di masa depan.');

        $this->actingAs($tutor, 'sanctum')
            ->postJson('/api/class-sessions', $this->payload(['quota' => 0]))
            ->assertStatus(422)
            ->assertJsonPath('errors.quota.0', 'Kuota minimal 1 peserta.');

        $this->actingAs($tutor, 'sanctum')
            ->postJson('/api/class-sessions', $this->payload(['price' => -1]))
            ->assertStatus(422)
            ->assertJsonPath('errors.price.0', 'Harga tidak boleh negatif.');
    }

    public function test_pemilik_bisa_mengubah_sesi_sebelum_mulai(): void
    {
        $tutor = $this->tutor();
        $session = ClassSession::factory()->create(['tutor_id' => $tutor->id]);

        $this->actingAs($tutor, 'sanctum')
            ->patchJson("/api/class-sessions/{$session->id}", [
                'title' => 'Judul Baru',
                'quota' => 20,
            ])
            ->assertOk()
            ->assertJsonPath('data.title', 'Judul Baru')
            ->assertJsonPath('data.quota', 20);

        $this->assertDatabaseHas('class_sessions', [
            'id' => $session->id,
            'title' => 'Judul Baru',
            'quota' => 20,
        ]);
    }

    public function test_tutor_lain_tidak_boleh_mengubah_atau_membatalkan(): void
    {
        $owner = $this->tutor();
        $other = $this->tutor();
        $session = ClassSession::factory()->create(['tutor_id' => $owner->id]);

        $this->actingAs($other, 'sanctum')
            ->patchJson("/api/class-sessions/{$session->id}", ['title' => 'Dibajak'])
            ->assertForbidden();

        $this->actingAs($other, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/cancel")
            ->assertForbidden();
    }

    public function test_sesi_tidak_bisa_diubah_setelah_mulai(): void
    {
        $tutor = $this->tutor();
        $session = ClassSession::factory()->create([
            'tutor_id' => $tutor->id,
            'start_time' => now()->addHour(),
        ]);

        Carbon::setTestNow(now()->addHours(2));

        $this->actingAs($tutor, 'sanctum')
            ->patchJson("/api/class-sessions/{$session->id}", ['title' => 'Terlambat'])
            ->assertForbidden();

        Carbon::setTestNow();
    }

    public function test_pemilik_bisa_membatalkan_sesi(): void
    {
        $tutor = $this->tutor();
        $session = ClassSession::factory()->create(['tutor_id' => $tutor->id]);

        $this->actingAs($tutor, 'sanctum')
            ->postJson("/api/class-sessions/{$session->id}/cancel")
            ->assertOk()
            ->assertJsonPath('data.status', 'cancelled');

        $this->assertDatabaseHas('class_sessions', [
            'id' => $session->id,
            'status' => 'cancelled',
        ]);
    }

    public function test_daftar_sesi_saya_hanya_milik_tutor_yang_login(): void
    {
        $tutor = $this->tutor();
        $other = $this->tutor();

        $first = ClassSession::factory()->create([
            'tutor_id' => $tutor->id,
            'start_time' => now()->addDay(),
        ]);
        $cancelled = ClassSession::factory()->create([
            'tutor_id' => $tutor->id,
            'start_time' => now()->addDays(3),
            'status' => 'cancelled',
        ]);
        ClassSession::factory()->create(['tutor_id' => $other->id]);

        $response = $this->actingAs($tutor, 'sanctum')
            ->getJson('/api/me/class-sessions')
            ->assertOk()
            ->assertJsonCount(2, 'data');

        $this->assertSame(
            [$first->id, $cancelled->id],
            array_column($response->json('data'), 'id'),
        );
        $this->assertSame('cancelled', $response->json('data.1.status'));
    }

    public function test_non_tutor_tidak_boleh_melihat_daftar_sesi_tutor(): void
    {
        $student = User::factory()->create(['is_tutor' => false]);

        $this->actingAs($student, 'sanctum')
            ->getJson('/api/me/class-sessions')
            ->assertForbidden();
    }

    public function test_status_turunan_live_dan_done(): void
    {
        Carbon::setTestNow('2026-12-10 12:00:00');

        $upcoming = ClassSession::factory()->create([
            'start_time' => Carbon::parse('2026-12-10 13:00:00'),
            'duration_minutes' => 60,
        ]);
        $live = ClassSession::factory()->create([
            'start_time' => Carbon::parse('2026-12-10 11:30:00'),
            'duration_minutes' => 60,
        ]);
        $done = ClassSession::factory()->create([
            'start_time' => Carbon::parse('2026-12-10 09:00:00'),
            'duration_minutes' => 60,
        ]);
        $cancelled = ClassSession::factory()->create([
            'start_time' => Carbon::parse('2026-12-10 13:00:00'),
            'status' => 'cancelled',
        ]);

        $this->assertSame('scheduled', $upcoming->status);
        $this->assertSame('live', $live->status);
        $this->assertSame('done', $done->status);
        $this->assertSame('cancelled', $cancelled->status);

        Carbon::setTestNow();
    }
}
