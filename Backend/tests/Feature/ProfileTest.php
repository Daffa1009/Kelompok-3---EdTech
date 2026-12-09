<?php

namespace Tests\Feature;

use App\Models\User;
use App\Support\Subjects;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class ProfileTest extends TestCase
{
    use RefreshDatabase;

    private function student(): User
    {
        return User::factory()->create(['is_tutor' => false]);
    }

    public function test_daftar_mapel_bisa_diakses_publik_dan_berasal_dari_satu_sumber(): void
    {
        $this->getJson('/api/subjects')
            ->assertOk()
            ->assertExactJson([
                'data' => Subjects::VALUES,
            ]);
    }

    public function test_me_mengembalikan_field_profil_baru_dan_mapel(): void
    {
        $user = $this->student();
        $user->forceFill([
            'institution' => 'SMA Negeri 1',
            'education' => 'S1 Pendidikan Matematika',
            'grade_level' => 'sma',
        ])->save();
        $user->userSubjects()->createMany([
            ['subject' => 'MATEMATIKA', 'kind' => 'expertise'],
            ['subject' => 'FISIKA', 'kind' => 'expertise'],
            ['subject' => 'CODING', 'kind' => 'interest'],
        ]);

        $this->actingAs($user, 'sanctum')
            ->getJson('/api/me')
            ->assertOk()
            ->assertJsonPath('data.institution', 'SMA Negeri 1')
            ->assertJsonPath('data.education', 'S1 Pendidikan Matematika')
            ->assertJsonPath('data.grade_level', 'sma')
            ->assertJsonPath('data.expertise_subjects', ['MATEMATIKA', 'FISIKA'])
            ->assertJsonPath('data.interest_subjects', ['CODING']);
    }

    public function test_patch_me_menyimpan_semua_field_dan_mapel(): void
    {
        $user = $this->student();

        $this->actingAs($user, 'sanctum')
            ->patchJson('/api/me', [
                'name' => 'Nama Baru',
                'bio' => 'Suka belajar matematika.',
                'institution' => 'Universitas Indonesia',
                'education' => 'Mahasiswa Teknik',
                'grade_level' => 'mahasiswa',
                'expertise_subjects' => ['MATEMATIKA', 'KIMIA'],
                'interest_subjects' => ['B. INGGRIS', 'CODING'],
            ])
            ->assertOk()
            ->assertJsonPath('data.name', 'Nama Baru')
            ->assertJsonPath('data.bio', 'Suka belajar matematika.')
            ->assertJsonPath('data.institution', 'Universitas Indonesia')
            ->assertJsonPath('data.education', 'Mahasiswa Teknik')
            ->assertJsonPath('data.grade_level', 'mahasiswa')
            ->assertJsonPath('data.expertise_subjects', ['MATEMATIKA', 'KIMIA'])
            ->assertJsonPath('data.interest_subjects', ['B. INGGRIS', 'CODING']);

        $this->assertDatabaseHas('users', [
            'id' => $user->id,
            'name' => 'Nama Baru',
            'institution' => 'Universitas Indonesia',
            'education' => 'Mahasiswa Teknik',
            'grade_level' => 'mahasiswa',
        ]);

        $this->assertDatabaseHas('user_subjects', [
            'user_id' => $user->id,
            'subject' => 'KIMIA',
            'kind' => 'expertise',
        ]);
        $this->assertDatabaseHas('user_subjects', [
            'user_id' => $user->id,
            'subject' => 'CODING',
            'kind' => 'interest',
        ]);
    }

    public function test_field_mapel_yang_tidak_dikirim_tidak_menghapus_data_lama(): void
    {
        $user = $this->student();
        $user->userSubjects()->createMany([
            ['subject' => 'MATEMATIKA', 'kind' => 'expertise'],
            ['subject' => 'FISIKA', 'kind' => 'interest'],
        ]);

        $this->actingAs($user, 'sanctum')
            ->patchJson('/api/me', ['bio' => 'Bio baru.'])
            ->assertOk()
            ->assertJsonPath('data.expertise_subjects', ['MATEMATIKA'])
            ->assertJsonPath('data.interest_subjects', ['FISIKA']);

        $this->assertDatabaseCount('user_subjects', 2);
    }

    public function test_array_kosong_hanya_menghapus_jenis_yang_dikirim(): void
    {
        $user = $this->student();
        $user->userSubjects()->createMany([
            ['subject' => 'MATEMATIKA', 'kind' => 'expertise'],
            ['subject' => 'FISIKA', 'kind' => 'interest'],
        ]);

        $this->actingAs($user, 'sanctum')
            ->patchJson('/api/me', ['interest_subjects' => []])
            ->assertOk()
            ->assertJsonPath('data.expertise_subjects', ['MATEMATIKA'])
            ->assertJsonPath('data.interest_subjects', []);

        $this->assertDatabaseHas('user_subjects', [
            'user_id' => $user->id,
            'subject' => 'MATEMATIKA',
            'kind' => 'expertise',
        ]);
        $this->assertDatabaseMissing('user_subjects', [
            'user_id' => $user->id,
            'kind' => 'interest',
        ]);
    }

    public function test_berpindah_mode_tidak_menghapus_data_tutor_maupun_siswa(): void
    {
        $user = $this->student();
        $user->userSubjects()->createMany([
            ['subject' => 'MATEMATIKA', 'kind' => 'expertise'],
            ['subject' => 'FISIKA', 'kind' => 'interest'],
        ]);
        $user->forceFill([
            'institution' => 'Kampus A',
            'education' => 'S1 Fisika',
            'grade_level' => 'mahasiswa',
        ])->save();

        $this->actingAs($user, 'sanctum')
            ->patchJson('/api/me', ['is_tutor' => true])
            ->assertOk()
            ->assertJsonPath('data.is_tutor', true)
            ->assertJsonPath('data.institution', 'Kampus A')
            ->assertJsonPath('data.expertise_subjects', ['MATEMATIKA'])
            ->assertJsonPath('data.interest_subjects', ['FISIKA']);

        $this->actingAs($user, 'sanctum')
            ->patchJson('/api/me', ['is_tutor' => false])
            ->assertOk()
            ->assertJsonPath('data.is_tutor', false)
            ->assertJsonPath('data.expertise_subjects', ['MATEMATIKA'])
            ->assertJsonPath('data.interest_subjects', ['FISIKA']);

        $this->assertDatabaseCount('user_subjects', 2);
    }

    public function test_validasi_profil_memakai_pesan_indonesia(): void
    {
        $user = $this->student();

        $this->actingAs($user, 'sanctum')
            ->patchJson('/api/me', [
                'name' => 'A',
                'bio' => str_repeat('a', 301),
                'grade_level' => 'kuliah',
            ])
            ->assertStatus(422)
            ->assertJsonPath('errors.name.0', 'Nama lengkap minimal 2 karakter.')
            ->assertJsonPath('errors.bio.0', 'Bio maksimal 300 karakter.')
            ->assertJsonPath(
                'errors.grade_level.0',
                'Jenjang pendidikan harus salah satu dari smp, sma, gap_year, atau mahasiswa.',
            );
    }

    public function test_mapel_harus_dari_daftar_dan_maksimal_lima_per_jenis(): void
    {
        $user = $this->student();

        $invalidSubject = $this->actingAs($user, 'sanctum')
            ->patchJson('/api/me', [
                'expertise_subjects' => ['MATEMATIKA', 'BIOLOGI'],
            ]);

        $invalidSubject->assertUnprocessable()
            ->assertJsonValidationErrors(['expertise_subjects.1']);
        $this->assertSame(
            'Mapel keahlian harus salah satu dari daftar mapel yang tersedia.',
            $invalidSubject->json('errors')['expertise_subjects.1'][0],
        );

        $tooMany = $this->actingAs($user, 'sanctum')
            ->patchJson('/api/me', [
                'interest_subjects' => [
                    'MATEMATIKA',
                    'B. INGGRIS',
                    'FISIKA',
                    'KIMIA',
                    'CODING',
                    'MATEMATIKA',
                ],
            ]);

        $tooMany->assertUnprocessable()
            ->assertJsonValidationErrors(['interest_subjects']);
        $this->assertSame(
            'Mapel minat maksimal 5.',
            $tooMany->json('errors')['interest_subjects'][0],
        );

        $this->assertDatabaseCount('user_subjects', 0);
    }

    public function test_mapel_duplikat_ditolak(): void
    {
        $user = $this->student();

        $response = $this->actingAs($user, 'sanctum')
            ->patchJson('/api/me', [
                'expertise_subjects' => ['FISIKA', 'FISIKA'],
            ]);

        $response->assertUnprocessable()
            ->assertJsonValidationErrors(['expertise_subjects.1']);
        $this->assertSame(
            'Mapel keahlian tidak boleh duplikat.',
            $response->json('errors')['expertise_subjects.1'][0],
        );
    }
}
