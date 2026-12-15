<?php

namespace App\Http\Requests;

use App\Support\Subjects;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

/**
 * Validasi pendaftaran akun tutor. Tutor baru selalu berstatus pending dan
 * harus disetujui admin sebelum boleh membuat sesi.
 */
class RegisterTutorRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    /**
     * @return array<string, mixed>
     */
    public function rules(): array
    {
        return [
            'name' => ['required', 'string', 'min:2', 'max:100'],
            'email' => ['required', 'string', 'email', 'max:255', 'unique:users,email'],
            'password' => ['required', 'string', 'min:6', 'max:255'],
            'institution' => ['required', 'string', 'max:100'],
            'education' => ['required', 'string', 'max:100'],
            'bio' => ['required', 'string', 'min:20', 'max:300'],
            'expertise_subjects' => ['required', 'array', 'min:1', 'max:5'],
            'expertise_subjects.*' => [
                'string',
                'distinct',
                Rule::in(Subjects::VALUES),
            ],
        ];
    }

    /**
     * @return array<string, string>
     */
    public function messages(): array
    {
        return [
            'name.required' => 'Nama lengkap wajib diisi.',
            'name.min' => 'Nama lengkap minimal 2 karakter.',
            'name.max' => 'Nama lengkap maksimal 100 karakter.',
            'email.required' => 'Email wajib diisi.',
            'email.email' => 'Format email tidak valid.',
            'email.unique' => 'Email sudah terdaftar.',
            'password.required' => 'Password wajib diisi.',
            'password.min' => 'Password minimal 6 karakter.',
            'institution.required' => 'Kampus atau instansi wajib diisi.',
            'institution.max' => 'Kampus atau instansi maksimal 100 karakter.',
            'education.required' => 'Gelar atau status pendidikan wajib diisi.',
            'education.max' => 'Gelar atau status pendidikan maksimal 100 karakter.',
            'bio.required' => 'Bio wajib diisi.',
            'bio.min' => 'Bio minimal 20 karakter.',
            'bio.max' => 'Bio maksimal 300 karakter.',
            'expertise_subjects.required' => 'Pilih minimal satu mata pelajaran keahlian.',
            'expertise_subjects.array' => 'Mapel keahlian harus berupa daftar.',
            'expertise_subjects.min' => 'Pilih minimal satu mata pelajaran keahlian.',
            'expertise_subjects.max' => 'Mapel keahlian maksimal 5.',
            'expertise_subjects.*.distinct' => 'Mapel keahlian tidak boleh duplikat.',
            'expertise_subjects.*.in' => 'Mapel keahlian harus salah satu dari daftar mapel yang tersedia.',
        ];
    }
}
