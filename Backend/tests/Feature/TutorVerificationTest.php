<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class TutorVerificationTest extends TestCase
{
    use RefreshDatabase;

    public function test_non_admin_ditolak_di_semua_endpoint_admin(): void
    {
        $student = User::factory()->student()->create();
        $tutor = User::factory()->tutor()->create();

        foreach ([$student, $tutor] as $user) {
            foreach ([
                '/api/admin/summary',
                '/api/admin/series',
                '/api/admin/top',
                '/api/admin/tutors',
                '/api/admin/users',
                '/api/admin/sessions',
                '/api/admin/transactions',
            ] as $endpoint) {
                $this->actingAs($user, 'sanctum')
                    ->getJson($endpoint)
                    ->assertForbidden();
            }
        }
    }

    public function test_admin_menyetujui_tutor_dan_mencatat_verifikator(): void
    {
        $admin = User::factory()->admin()->create();
        $tutor = User::factory()->tutor(User::TUTOR_PENDING)->create();

        $this->actingAs($admin, 'sanctum')
            ->postJson("/api/admin/tutors/{$tutor->id}/approve")
            ->assertOk()
            ->assertJsonPath('data.tutor_status', 'approved');

        $tutor->refresh();

        $this->assertSame(User::TUTOR_APPROVED, $tutor->tutor_status);
        $this->assertSame($admin->id, $tutor->verified_by);
        $this->assertNotNull($tutor->verified_at);

        $this->actingAs($tutor, 'sanctum')
            ->getJson('/api/me')
            ->assertJsonPath('data.verified', true);
    }

    public function test_admin_menolak_tutor_dengan_alasan_wajib(): void
    {
        $admin = User::factory()->admin()->create();
        $tutor = User::factory()->tutor(User::TUTOR_PENDING)->create();

        $this->actingAs($admin, 'sanctum')
            ->postJson("/api/admin/tutors/{$tutor->id}/reject", [])
            ->assertStatus(422)
            ->assertJsonPath('errors.reason.0', 'Alasan penolakan wajib diisi.');

        $this->actingAs($admin, 'sanctum')
            ->postJson("/api/admin/tutors/{$tutor->id}/reject", [
                'reason' => 'Bio belum menjelaskan pengalaman mengajar.',
            ])
            ->assertOk()
            ->assertJsonPath('data.tutor_status', 'rejected')
            ->assertJsonPath(
                'data.rejection_reason',
                'Bio belum menjelaskan pengalaman mengajar.',
            );

        $this->assertDatabaseHas('users', [
            'id' => $tutor->id,
            'tutor_status' => 'rejected',
            'verified_by' => $admin->id,
        ]);
    }

    public function test_queue_tutor_bisa_difilter_status(): void
    {
        $admin = User::factory()->admin()->create();
        User::factory()->tutor(User::TUTOR_PENDING)->create();
        User::factory()->tutor()->create();

        $this->actingAs($admin, 'sanctum')
            ->getJson('/api/admin/tutors?status=pending')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.tutor_status', 'pending');
    }
}
