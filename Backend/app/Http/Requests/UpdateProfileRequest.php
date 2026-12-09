<?php

namespace App\Http\Requests;

use App\Support\Subjects;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

/**
 * Validasi data saat user mengubah profilnya.
 */
class UpdateProfileRequest extends FormRequest
{
    /**
     * Izin akses tidak dicek di sini, jadi selalu true.
     */
    public function authorize(): bool
    {
        return true;
    }

    /**
     * Aturan validasi untuk update profil.
     * Aturan 'sometimes' berarti field hanya divalidasi jika dikirim,
     * jadi user boleh mengubah sebagian data saja.
     *
     * @return array<string, mixed>
     */
    public function rules(): array
    {
        return [
            'name' => ['sometimes', 'required', 'string', 'min:2', 'max:100'],
            'bio' => ['sometimes', 'nullable', 'string', 'max:300'],
            'institution' => ['sometimes', 'nullable', 'string', 'max:100'],
            'education' => ['sometimes', 'nullable', 'string', 'max:100'],
            'grade_level' => [
                'sometimes',
                'nullable',
                'string',
                Rule::in(['smp', 'sma', 'gap_year', 'mahasiswa']),
            ],
            'is_tutor' => ['sometimes', 'boolean'],

            'expertise_subjects' => ['sometimes', 'array', 'max:5'],
            'expertise_subjects.*' => [
                'string',
                'distinct',
                Rule::in(Subjects::VALUES),
            ],
            'interest_subjects' => ['sometimes', 'array', 'max:5'],
            'interest_subjects.*' => [
                'string',
                'distinct',
                Rule::in(Subjects::VALUES),
            ],
        ];
    }

    /**
     * Pesan error kustom jika validasi gagal.
     *
     * @return array<string, string>
     */
    public function messages(): array
    {
        return [
            'name.required' => 'Nama lengkap wajib diisi.',
            'name.min' => 'Nama lengkap minimal 2 karakter.',
            'name.max' => 'Nama lengkap maksimal 100 karakter.',
            'bio.string' => 'Bio harus berupa teks.',
            'bio.max' => 'Bio maksimal 300 karakter.',
            'institution.string' => 'Institusi harus berupa teks.',
            'institution.max' => 'Institusi maksimal 100 karakter.',
            'education.string' => 'Pendidikan harus berupa teks.',
            'education.max' => 'Pendidikan maksimal 100 karakter.',
            'grade_level.string' => 'Jenjang pendidikan tidak valid.',
            'grade_level.in' => 'Jenjang pendidikan harus salah satu dari smp, sma, gap_year, atau mahasiswa.',
            'is_tutor.boolean' => 'Mode tutor tidak valid.',
            'expertise_subjects.array' => 'Mapel keahlian harus berupa daftar.',
            'expertise_subjects.max' => 'Mapel keahlian maksimal 5.',
            'expertise_subjects.*.string' => 'Mapel keahlian tidak valid.',
            'expertise_subjects.*.distinct' => 'Mapel keahlian tidak boleh duplikat.',
            'expertise_subjects.*.in' => 'Mapel keahlian harus salah satu dari daftar mapel yang tersedia.',
            'interest_subjects.array' => 'Mapel minat harus berupa daftar.',
            'interest_subjects.max' => 'Mapel minat maksimal 5.',
            'interest_subjects.*.string' => 'Mapel minat tidak valid.',
            'interest_subjects.*.distinct' => 'Mapel minat tidak boleh duplikat.',
            'interest_subjects.*.in' => 'Mapel minat harus salah satu dari daftar mapel yang tersedia.',
        ];
    }
}
