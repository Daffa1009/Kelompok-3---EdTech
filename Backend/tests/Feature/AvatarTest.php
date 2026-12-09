<?php

namespace Tests\Feature;

use App\Models\ClassSession;
use App\Models\Enrollment;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class AvatarTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();

        Storage::fake('local');
        Storage::fake('public');
        Cache::flush();
    }

    public function test_unggah_avatar_valid_menyimpan_di_disk_privat_dan_mengembalikan_url(): void
    {
        Carbon::setTestNow('2026-12-10 12:00:00');

        try {
            $user = User::factory()->create();
            $file = UploadedFile::fake()->image('profil.jpg', 200, 200);

            $response = $this->actingAs($user, 'sanctum')
                ->postJson('http://192.168.1.7:8000/api/me/avatar', [
                    'avatar' => $file,
                ]);

            $response->assertOk();

            $user->refresh();
            $expectedUrl = "http://192.168.1.7:8000/api/avatars/{$user->id}?v={$user->updated_at->timestamp}";

            $response->assertJsonPath('data.avatar_url', $expectedUrl);
            $this->assertNotNull($user->avatar_path);
            $this->assertStringStartsWith('avatars/', $user->avatar_path);
            Storage::disk('public')->assertExists($user->avatar_path);
            Storage::disk('local')->assertMissing($user->avatar_path);
        } finally {
            Carbon::setTestNow();
        }
    }

    public function test_unggah_ditolak_jika_bukan_gambar_atau_svg(): void
    {
        $user = User::factory()->create();

        $textFile = UploadedFile::fake()->create('dokumen.pdf', 50, 'application/pdf');
        $svgFile = UploadedFile::fake()->createWithContent(
            'gambar.svg',
            '<svg xmlns="http://www.w3.org/2000/svg" width="200" height="200"></svg>',
        );

        $this->actingAs($user, 'sanctum')
            ->postJson('/api/me/avatar', ['avatar' => $textFile])
            ->assertUnprocessable()
            ->assertJsonValidationErrors('avatar');

        $this->actingAs($user, 'sanctum')
            ->postJson('/api/me/avatar', ['avatar' => $svgFile])
            ->assertUnprocessable()
            ->assertJsonValidationErrors('avatar');

        $this->assertNull($user->fresh()->avatar_path);
    }

    public function test_unggah_ditolak_jika_terlalu_besar_atau_dimensi_kurang(): void
    {
        $user = User::factory()->create();

        $tooBig = UploadedFile::fake()->create('besar.jpg', 2049, 'image/jpeg');
        $tooSmall = UploadedFile::fake()->image('kecil.png', 99, 99);

        $this->actingAs($user, 'sanctum')
            ->postJson('/api/me/avatar', ['avatar' => $tooBig])
            ->assertUnprocessable()
            ->assertJsonValidationErrors('avatar');

        $this->actingAs($user, 'sanctum')
            ->postJson('/api/me/avatar', ['avatar' => $tooSmall])
            ->assertUnprocessable()
            ->assertJsonValidationErrors('avatar');

        $this->assertNull($user->fresh()->avatar_path);
    }

    public function test_ganti_foto_menghapus_file_lama(): void
    {
        $user = User::factory()->create();

        $this->actingAs($user, 'sanctum')
            ->postJson('/api/me/avatar', [
                'avatar' => UploadedFile::fake()->image('pertama.png', 150, 150),
            ])
            ->assertOk();

        $firstPath = $user->fresh()->avatar_path;
        Storage::disk('public')->assertExists($firstPath);

        $this->actingAs($user, 'sanctum')
            ->postJson('/api/me/avatar', [
                'avatar' => UploadedFile::fake()->image('kedua.jpg', 150, 150),
            ])
            ->assertOk();

        $secondPath = $user->fresh()->avatar_path;
        $this->assertNotSame($firstPath, $secondPath);
        Storage::disk('public')->assertMissing($firstPath);
        Storage::disk('public')->assertExists($secondPath);
    }

    public function test_hapus_foto_menghapus_file_dan_mengosongkan_avatar(): void
    {
        $user = User::factory()->create();

        $this->actingAs($user, 'sanctum')
            ->postJson('/api/me/avatar', [
                'avatar' => UploadedFile::fake()->image('profil.jpg', 150, 150),
            ])
            ->assertOk();

        $path = $user->fresh()->avatar_path;
        Storage::disk('public')->assertExists($path);

        $this->actingAs($user, 'sanctum')
            ->deleteJson('/api/me/avatar')
            ->assertOk()
            ->assertJsonPath('data.avatar_path', null)
            ->assertJsonPath('data.avatar_url', null);

        $this->assertNull($user->fresh()->avatar_path);
        Storage::disk('public')->assertMissing($path);
    }

    public function test_endpoint_publik_mengembalikan_foto_dengan_header_cache_dan_cors(): void
    {
        $user = User::factory()->create();

        $this->actingAs($user, 'sanctum')
            ->postJson('/api/me/avatar', [
                'avatar' => UploadedFile::fake()->image('profil.png', 150, 150),
            ])
            ->assertOk();

        $this->app['auth']->forgetGuards();

        $response = $this->withHeaders(['Origin' => 'http://localhost:5000'])
            ->get("/api/avatars/{$user->id}");

        $response->assertOk()
            ->assertHeader('Content-Type', 'image/png')
            ->assertHeader('Access-Control-Allow-Origin', 'http://localhost:5000');

        $cacheControl = (string) $response->headers->get('Cache-Control');
        $this->assertStringContainsString('public', $cacheControl);
    }

    public function test_user_lain_tidak_bisa_mengubah_atau_menghapus_foto_orang_lain(): void
    {
        $owner = User::factory()->create();
        $other = User::factory()->create();

        $this->actingAs($owner, 'sanctum')
            ->postJson('/api/me/avatar', [
                'avatar' => UploadedFile::fake()->image('owner.jpg', 150, 150),
            ])
            ->assertOk();

        $ownerPath = $owner->fresh()->avatar_path;

        $this->actingAs($other, 'sanctum')
            ->postJson('/api/me/avatar', [
                'avatar' => UploadedFile::fake()->image('other.jpg', 150, 150),
            ])
            ->assertOk();

        $this->actingAs($other, 'sanctum')
            ->deleteJson('/api/me/avatar')
            ->assertOk();

        $this->assertSame($ownerPath, $owner->fresh()->avatar_path);
        Storage::disk('public')->assertExists($ownerPath);

        $this->app['auth']->forgetGuards();

        $this->postJson('/api/me/avatar', [
            'avatar' => UploadedFile::fake()->image('anon.jpg', 150, 150),
        ])->assertUnauthorized();
    }

    public function test_rate_limit_unggah_avatar_10_per_menit(): void
    {
        $user = User::factory()->create();

        for ($i = 0; $i < 10; $i++) {
            $this->actingAs($user, 'sanctum')
                ->postJson('/api/me/avatar', [
                    'avatar' => UploadedFile::fake()->image("avatar{$i}.jpg", 120, 120),
                ])
                ->assertOk();
        }

        $this->actingAs($user, 'sanctum')
            ->postJson('/api/me/avatar', [
                'avatar' => UploadedFile::fake()->image('avatar11.jpg', 120, 120),
            ])
            ->assertTooManyRequests()
            ->assertJsonPath('code', 'too_many_requests');
    }

    public function test_avatar_url_ikut_dikembalikan_pada_sesi_video_token_dan_chat(): void
    {
        config([
            'services.agora.app_id' => 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
            'services.agora.app_certificate' => 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
        ]);

        $tutor = User::factory()->create(['is_tutor' => true]);
        $student = User::factory()->create(['is_tutor' => false]);

        $this->actingAs($tutor, 'sanctum')
            ->postJson('/api/me/avatar', [
                'avatar' => UploadedFile::fake()->image('tutor.jpg', 150, 150),
            ])
            ->assertOk();

        $this->actingAs($student, 'sanctum')
            ->postJson('/api/me/avatar', [
                'avatar' => UploadedFile::fake()->image('student.png', 150, 150),
            ])
            ->assertOk();

        $tutor->refresh();
        $student->refresh();

        $session = ClassSession::factory()->create([
            'tutor_id' => $tutor->id,
            'start_time' => now()->addMinutes(5),
            'duration_minutes' => 60,
        ]);

        Enrollment::factory()->create([
            'class_session_id' => $session->id,
            'student_id' => $student->id,
            'status' => 'confirmed',
        ]);

        $expectedTutorUrl = "http://192.168.1.7:8000/api/avatars/{$tutor->id}?v={$tutor->updated_at->timestamp}";
        $expectedStudentUrl = "http://192.168.1.7:8000/api/avatars/{$student->id}?v={$student->updated_at->timestamp}";

        $this->actingAs($student, 'sanctum')
            ->getJson('http://192.168.1.7:8000/api/class-sessions')
            ->assertOk()
            ->assertJsonPath('data.0.tutor.avatar_url', $expectedTutorUrl);

        $this->actingAs($student, 'sanctum')
            ->getJson("http://192.168.1.7:8000/api/class-sessions/{$session->id}")
            ->assertOk()
            ->assertJsonPath('data.tutor.avatar_url', $expectedTutorUrl);

        $this->actingAs($student, 'sanctum')
            ->postJson("http://192.168.1.7:8000/api/class-sessions/{$session->id}/video-token")
            ->assertOk()
            ->assertJsonPath('data.participants.tutor.avatar_url', $expectedTutorUrl)
            ->assertJsonPath('data.participants.students.0.avatar_url', $expectedStudentUrl);

        $this->actingAs($student, 'sanctum')
            ->postJson("http://192.168.1.7:8000/api/class-sessions/{$session->id}/messages", [
                'body' => 'Halo tutor',
            ])
            ->assertCreated()
            ->assertJsonPath('data.avatar_url', $expectedStudentUrl);

        $this->actingAs($tutor, 'sanctum')
            ->getJson("http://192.168.1.7:8000/api/class-sessions/{$session->id}/messages")
            ->assertOk()
            ->assertJsonPath('data.messages.0.avatar_url', $expectedStudentUrl);
    }
}
