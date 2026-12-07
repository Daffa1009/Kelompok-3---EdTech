<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;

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
            // Nama lengkap: teks, 2-100 karakter
            'name' => ['sometimes', 'required', 'string', 'min:2', 'max:100'],

            // Bio: boleh dikosongkan, maksimal 500 karakter
            'bio' => ['sometimes', 'nullable', 'string', 'max:500'],

            // Mode tutor: harus bernilai boolean (true/false)
            'is_tutor' => ['sometimes', 'boolean'],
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
            'bio.max' => 'Bio maksimal 500 karakter.',
            'is_tutor.boolean' => 'Mode tutor tidak valid.',
        ];
    }
}