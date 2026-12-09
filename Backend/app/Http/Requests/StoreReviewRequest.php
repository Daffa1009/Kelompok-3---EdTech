<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;

/**
 * Validasi data saat user memberi ulasan (review).
 */
class StoreReviewRequest extends FormRequest
{
    /**
     * Izin akses tidak dicek di sini, jadi selalu true.
     */
    public function authorize(): bool
    {
        return true;
    }

    /**
     * Aturan validasi untuk input review.
     *
     * @return array<string, mixed>
     */
    public function rules(): array
    {
        return [
            // Rating: wajib, angka bulat, 1-5 (bintang)
            'rating' => ['required', 'integer', 'min:1', 'max:5'],

            // Komentar: boleh kosong, teks, maksimal 300 karakter
            'comment' => ['nullable', 'string', 'max:300'],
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
            'rating.required' => 'Rating wajib dipilih.',
            'rating.integer' => 'Rating harus berupa angka.',
            'rating.min' => 'Rating minimal 1 bintang.',
            'rating.max' => 'Rating maksimal 5 bintang.',
            'comment.max' => 'Komentar maksimal 300 karakter.',
        ];
    }
}
