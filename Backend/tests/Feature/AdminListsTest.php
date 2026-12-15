<?php

namespace Tests\Feature;

use App\Models\ClassSession;
use App\Models\Enrollment;
use App\Models\Transaction;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class AdminListsTest extends TestCase
{
    use RefreshDatabase;

    public function test_pengguna_bisa_dicari_dan_difilter_role(): void
    {
        $admin = User::factory()->admin()->create();
        User::factory()->student()->create(['name' => 'Siti Rahma']);
        User::factory()->tutor()->create(['name' => 'Nadia Putri']);

        $this->actingAs($admin, 'sanctum')
            ->getJson('/api/admin/users?role=student&q=Siti')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.name', 'Siti Rahma')
            ->assertJsonPath('data.0.role', 'student')
            ->assertJsonPath('meta.total', 1);
    }

    public function test_sesi_bisa_difilter_status(): void
    {
        $admin = User::factory()->admin()->create();
        $tutor = User::factory()->tutor()->create();

        ClassSession::factory()->create([
            'tutor_id' => $tutor->id,
            'title' => 'Sesi Terjadwal',
            'start_time' => now()->addDay(),
        ]);
        ClassSession::factory()->create([
            'tutor_id' => $tutor->id,
            'title' => 'Sesi Dibatalkan',
            'status' => 'cancelled',
        ]);

        $this->actingAs($admin, 'sanctum')
            ->getJson('/api/admin/sessions?status=cancelled')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.title', 'Sesi Dibatalkan')
            ->assertJsonPath('data.0.status', 'cancelled');
    }

    public function test_transaksi_bisa_difilter_status_dan_dipaginasi(): void
    {
        $admin = User::factory()->admin()->create();
        $tutor = User::factory()->tutor()->create();
        $student = User::factory()->student()->create();
        $session = ClassSession::factory()->create(['tutor_id' => $tutor->id]);
        $enrollment = Enrollment::factory()->create([
            'class_session_id' => $session->id,
            'student_id' => $student->id,
        ]);

        Transaction::factory()->paid()->create([
            'enrollment_id' => $enrollment->id,
            'order_id' => 'AJR-PAID-1',
        ]);
        Transaction::factory()->create([
            'enrollment_id' => $enrollment->id,
            'order_id' => 'AJR-PENDING-1',
        ]);

        $this->actingAs($admin, 'sanctum')
            ->getJson('/api/admin/transactions?status=paid')
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.order_id', 'AJR-PAID-1')
            ->assertJsonPath('data.0.student_name', $student->name)
            ->assertJsonPath('meta.total', 1);
    }
}
