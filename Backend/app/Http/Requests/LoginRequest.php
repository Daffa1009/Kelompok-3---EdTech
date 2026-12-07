<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;

/**
 * LoginRequest
 *
 * Form Request untuk memvalidasi data saat user login.
 * Validasi dijalankan otomatis oleh Laravel sebelum masuk ke controller,
 * jadi controller hanya menerima data yang sudah valid.
 */
class LoginRequest extends FormRequest
{
    /**
     * Menentukan apakah user boleh melakukan request ini.
     * Dikembalikan true karena halaman login harus bisa diakses siapa saja
     * (user belum login, jadi tidak ada pengecekan hak akses).
     */
    public function authorize(): bool
    {
        return true;
    }

    /**
     * Aturan validasi untuk input login.
     *
     * @return array<string, mixed>
     */
    public function rules(): array
    {
        return [
            // Email: wajib diisi, harus berupa teks, dan formatnya harus email valid
            'email' => ['required', 'string', 'email'],

            // Password: wajib diisi dan berupa teks
            // (tidak ada aturan min/max karena di sini hanya mencocokkan password yang sudah ada)
            'password' => ['required', 'string'],
        ];
    }

    /**
     * Pesan error kustom dalam bahasa Indonesia.
     * Format key: 'nama_field.aturan' => 'pesan error'.
     * Pesan ini akan dikirim ke aplikasi jika validasi gagal.
     *
     * @return array<string, string>
     */
    public function messages(): array
    {
        return [
            // Muncul jika kolom email kosong
            'email.required' => 'Email wajib diisi.',

            // Muncul jika isi email tidak sesuai format (contoh: tanpa tanda @)
            'email.email' => 'Format email tidak valid.',

            // Muncul jika kolom password kosong
            'password.required' => 'Password wajib diisi.',
        ];
    }
}