<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class AdminCommandsTest extends TestCase
{
    use RefreshDatabase;

    public function test_ensure_admin_idempoten(): void
    {
        putenv('ADMIN_EMAIL=admin@ajarin.test');
        putenv('ADMIN_PASSWORD=rahasia123');
        putenv('ADMIN_NAME=Admin Uji');
        $_ENV['ADMIN_EMAIL'] = 'admin@ajarin.test';
        $_ENV['ADMIN_PASSWORD'] = 'rahasia123';
        $_ENV['ADMIN_NAME'] = 'Admin Uji';

        $this->artisan('ajarin:ensure-admin')->assertSuccessful();
        $this->artisan('ajarin:ensure-admin')->assertSuccessful();

        $this->assertDatabaseCount('users', 1);
        $this->assertDatabaseHas('users', [
            'email' => 'admin@ajarin.test',
            'role' => 'admin',
        ]);
    }

    public function test_command_verifikasi_tutor(): void
    {
        $tutor = User::factory()->tutor(User::TUTOR_PENDING)->create([
            'email' => 'tutor@ajarin.test',
        ]);

        $this->artisan('ajarin:tutor', [
            'email' => 'tutor@ajarin.test',
            'action' => 'reject',
        ])->assertExitCode(1);

        $this->artisan('ajarin:tutor', [
            'email' => 'tutor@ajarin.test',
            'action' => 'reject',
            '--reason' => 'Bio kurang lengkap.',
        ])->assertSuccessful();

        $this->assertSame(User::TUTOR_REJECTED, $tutor->refresh()->tutor_status);

        $this->artisan('ajarin:tutor', [
            'email' => 'tutor@ajarin.test',
            'action' => 'approve',
        ])->assertSuccessful();

        $this->assertSame(User::TUTOR_APPROVED, $tutor->refresh()->tutor_status);
        $this->assertNotNull($tutor->verified_at);
    }
}
