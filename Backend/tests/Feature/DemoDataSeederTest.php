<?php

namespace Tests\Feature;

use App\Models\ClassSession;
use App\Models\User;
use Database\Seeders\DemoDataSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class DemoDataSeederTest extends TestCase
{
    use RefreshDatabase;

    public function test_seeder_demo_idempotent(): void
    {
        $this->seed(DemoDataSeeder::class);

        $this->assertSame(4, User::count());
        $this->assertSame(3, User::where('role', User::ROLE_TUTOR)->count());
        $this->assertSame(1, User::where('role', User::ROLE_STUDENT)->count());
        $this->assertSame(13, ClassSession::count());
        $this->assertSame(12, ClassSession::where('status', 'scheduled')->count());
        $this->assertSame(1, ClassSession::where('status', 'cancelled')->count());

        $sessions = ClassSession::all();
        $this->assertSame(7, $sessions->where('status', 'scheduled')->count());
        $this->assertSame(1, $sessions->where('status', 'live')->count());
        $this->assertSame(4, $sessions->where('status', 'done')->count());
        $this->assertSame(1, $sessions->where('status', 'cancelled')->count());

        $this->seed(DemoDataSeeder::class);

        $this->assertSame(4, User::count());
        $this->assertSame(13, ClassSession::count());
    }
}
