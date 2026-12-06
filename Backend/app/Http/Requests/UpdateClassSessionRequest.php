<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;

/**
 * Validasi data saat tutor mengubah sesi kelas yang sudah ada.
 */
class UpdateClassSessionRequest extends FormRequest
{
    /**
     * Izin akses tidak dicek di sini, jadi selalu true.
     */
    public function authorize(): bool
    {
        return true;
    }

    /**
     * Aturan validasi untuk update sesi kelas.
     * Aturan 'sometimes' berarti field hanya divalidasi jika dikirim,
     * jadi update boleh sebagian (tidak harus mengirim semua field).
     *
     * @return array<string, mixed>
     */
    public function rules(): array
    {
        return [
            // Judul sesi: 3-150 karakter
            'title' => ['sometimes', 'required', 'string', 'min:3', 'max:150'],

            // Mata pelajaran: 2-50 karakter
            'subject' => ['sometimes', 'required', 'string', 'min:2', 'max:50'],

            // Deskripsi: boleh dikosongkan, maksimal 1000 karakter
            'description' => ['sometimes', 'nullable', 'string', 'max:1000'],

            // Waktu mulai: format tanggal valid dan harus di masa depan
            'start_time' => ['sometimes', 'required', 'date', 'after:now'],

            // Durasi dalam menit: angka bulat, 15-480 menit
            'duration_minutes' => ['sometimes', 'required', 'integer', 'min:15', 'max:480'],

            // Kuota peserta: angka bulat, 1-100 orang
            'quota' => ['sometimes', 'required', 'integer', 'min:1', 'max:100'],

            // Harga dalam Rupiah: angka bulat, 0 (gratis) sampai 100 juta
            'price' => ['sometimes', 'required', 'integer', 'min:0', 'max:100000000'],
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
            'title.required' => 'Judul sesi wajib diisi.',
            'title.min' => 'Judul sesi minimal 3 karakter.',
            'subject.required' => 'Mata pelajaran wajib diisi.',
            'subject.min' => 'Mata pelajaran minimal 2 karakter.',
            'start_time.date' => 'Format tanggal dan jam sesi tidak valid.',
            'start_time.after' => 'Waktu sesi harus di masa depan.',
            'duration_minutes.integer' => 'Durasi harus berupa angka menit.',
            'duration_minutes.min' => 'Durasi minimal 15 menit.',
            'duration_minutes.max' => 'Durasi maksimal 480 menit.',
            'quota.integer' => 'Kuota harus berupa angka.',
            'quota.min' => 'Kuota minimal 1 peserta.',
            'quota.max' => 'Kuota maksimal 100 peserta.',
            'price.integer' => 'Harga harus berupa angka Rupiah.',
            'price.min' => 'Harga tidak boleh negatif.',
        ];
    }
}