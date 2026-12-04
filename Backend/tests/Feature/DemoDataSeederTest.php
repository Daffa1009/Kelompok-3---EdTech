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

        $this->assertSame(2, User::where('is_tutor', true)->count());
        $this->assertSame(8, ClassSession::count());
        $this->assertSame(8, ClassSession::where('start_time', '>', now())->count());
        $this->assertSame(8, ClassSession::where('status', 'scheduled')->count());

        $this->seed(DemoDataSeeder::class);

        $this->assertSame(2, User::where('is_tutor', true)->count());
        $this->assertSame(8, ClassSession::count());
    }
}
