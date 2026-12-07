<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;

/**
 * Validasi data pendaftaran user baru.
 */
class RegisterRequest extends FormRequest
{
    /**
     * Semua orang boleh mendaftar, jadi selalu true.
     */
    public function authorize(): bool
    {
        return true;
    }

    /**
     * Aturan validasi untuk input register.
     *
     * @return array<string, mixed>
     */
    public function rules(): array
    {
        return [
            // Nama: wajib, teks, 2-100 karakter
            'name' => ['required', 'string', 'min:2', 'max:100'],

            // Email: wajib, format valid, maksimal 255 karakter, dan belum terdaftar di tabel users
            'email' => ['required', 'string', 'email', 'max:255', 'unique:users,email'],

            // Password: wajib, teks, 6-255 karakter
            'password' => ['required', 'string', 'min:6', 'max:255'],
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
            'email.required' => 'Email wajib diisi.',
            'email.email' => 'Format email tidak valid.',
            'email.unique' => 'Email sudah terdaftar.',
            'password.required' => 'Password wajib diisi.',
            'password.min' => 'Password minimal 6 karakter.',
        ];
    }
}