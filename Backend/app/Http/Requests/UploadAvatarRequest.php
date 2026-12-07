<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;

/**
 * Validasi file foto profil (avatar) yang diunggah user.
 */
class UploadAvatarRequest extends FormRequest
{
    /**
     * Izin akses tidak dicek di sini, jadi selalu true.
     */
    public function authorize(): bool
    {
        return true;
    }

    /**
     * Aturan validasi untuk unggah foto profil.
     *
     * @return array<string, mixed>
     */
    public function rules(): array
    {
        return [
            'avatar' => [
                // Wajib diisi
                'required',

                // Harus berupa file yang berhasil diunggah
                'file',

                // Cek ekstensi file: hanya JPG, JPEG, PNG, atau WebP
                'mimes:jpg,jpeg,png,webp',

                // Cek tipe MIME asli file (lapisan keamanan tambahan selain ekstensi)
                'mimetypes:image/jpeg,image/png,image/webp',

                // Ukuran maksimal 2048 KB (2 MB)
                'max:2048',

                // Dimensi gambar minimal 100x100 piksel
                'dimensions:min_width=100,min_height=100',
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
            'avatar.required' => 'Foto profil wajib dipilih.',
            'avatar.file' => 'File foto profil tidak valid.',
            'avatar.mimes' => 'Format foto harus JPG, JPEG, PNG, atau WebP.',
            'avatar.mimetypes' => 'Format foto harus JPG, JPEG, PNG, atau WebP.',
            'avatar.max' => 'Ukuran foto maksimal 2 MB.',
            'avatar.dimensions' => 'Dimensi foto minimal 100x100 piksel.',
        ];
    }
}