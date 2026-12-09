<?php

namespace Tests\Feature;

use App\Models\ClassSession;
use App\Models\Review;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class TutorReviewListTest extends TestCase
{
    use RefreshDatabase;

    private function tutor(): User
    {
        return User::factory()->create(['is_tutor' => true]);
    }

    public function test_ulasan_tutor_bisa_diakses_publik_dengan_paginasi(): void
    {
        $tutor = $this->tutor();
        $otherTutor = $this->tutor();
        $student = User::factory()->create(['name' => 'Budi Santoso']);
        $otherStudent = User::factory()->create(['name' => 'Siti Aminah']);

        $session = ClassSession::factory()->create(['tutor_id' => $tutor->id]);
        $otherSession = ClassSession::factory()->create([
            'tutor_id' => $otherTutor->id,
        ]);

        Review::factory()->create([
            'class_session_id' => $session->id,
            'student_id' => $student->id,
            'rating' => 5,
            'comment' => 'Penjelasannya bagus.',
        ]);
        Review::factory()->create([
            'class_session_id' => $otherSession->id,
            'student_id' => $otherStudent->id,
            'rating' => 1,
        ]);

        $this->getJson("/api/tutors/{$tutor->id}/reviews")
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.rating', 5)
            ->assertJsonPath('data.0.comment', 'Penjelasannya bagus.')
            ->assertJsonPath('data.0.student_first_name', 'Budi')
            ->assertJsonPath('data.0.class_session_id', $session->id)
            ->assertJsonPath('meta.total', 1)
            ->assertJsonPath('meta.current_page', 1);
    }

    public function test_ulasan_tutor_berpaginasi_sepuluh_per_halaman(): void
    {
        $tutor = $this->tutor();
        $student = User::factory()->create(['name' => 'Budi Santoso']);

        foreach (range(1, 11) as $index) {
            $session = ClassSession::factory()->create([
                'tutor_id' => $tutor->id,
            ]);

            Review::factory()->create([
                'class_session_id' => $session->id,
                'student_id' => $student->id,
                'rating' => 4,
            ]);
        }

        $this->getJson("/api/tutors/{$tutor->id}/reviews")
            ->assertOk()
            ->assertJsonCount(10, 'data')
            ->assertJsonPath('meta.total', 11)
            ->assertJsonPath('meta.last_page', 2);

        $this->getJson("/api/tutors/{$tutor->id}/reviews?page=2")
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('meta.current_page', 2);
    }

    public function test_ulasan_hanya_untuk_user_yang_benar_benar_tutor(): void
    {
        $student = User::factory()->create(['is_tutor' => false]);

        $this->getJson("/api/tutors/{$student->id}/reviews")
            ->assertNotFound()
            ->assertJsonPath('code', 'not_found');
    }

    public function test_tutor_tanpa_ulasan_mengembalikan_daftar_kosong(): void
    {
        $tutor = $this->tutor();

        $this->getJson("/api/tutors/{$tutor->id}/reviews")
            ->assertOk()
            ->assertJsonCount(0, 'data')
            ->assertJsonPath('meta.total', 0);
    }
}
