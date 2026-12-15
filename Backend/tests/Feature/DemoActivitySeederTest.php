<?php

namespace Tests\Feature;

use App\Models\ClassSession;
use App\Models\Enrollment;
use App\Models\Review;
use App\Models\Transaction;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class DemoActivitySeederTest extends TestCase
{
    use RefreshDatabase;

    public function test_dataset_demo_lengkap_dan_idempotent(): void
    {
        $this->seed();

        $this->assertSame(7, User::count());
        $this->assertSame(4, User::where('role', User::ROLE_TUTOR)->count());
        $this->assertSame(3, User::where('role', User::ROLE_STUDENT)->count());
        $this->assertSame(15, ClassSession::count());
        $this->assertSame(25, Enrollment::count());
        $this->assertSame(19, Transaction::count());
        $this->assertSame(11, Review::count());
        $this->assertSame(
            12,
            Enrollment::whereNotNull('joined_at')->where('status', 'confirmed')->count(),
        );

        $raka = User::where('email', 'demo.tutor1@ajarin.test')->firstOrFail();
        $nadia = User::where('email', 'demo.tutor2@ajarin.test')->firstOrFail();
        $bagas = User::where('email', 'demo.tutor3@ajarin.test')->firstOrFail();

        $this->assertSame(6, $raka->rating_count);
        $this->assertSame(4.5, $raka->rating_avg);
        $this->assertSame(2, $nadia->rating_count);
        $this->assertSame(4.5, $nadia->rating_avg);
        $this->assertSame(3, $bagas->rating_count);
        $this->assertSame(4.67, $bagas->rating_avg);

        $this->seed();

        $this->assertSame(7, User::count());
        $this->assertSame(15, ClassSession::count());
        $this->assertSame(25, Enrollment::count());
        $this->assertSame(19, Transaction::count());
        $this->assertSame(11, Review::count());
    }
}
