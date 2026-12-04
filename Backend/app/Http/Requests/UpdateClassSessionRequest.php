<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;

class UpdateClassSessionRequest extends FormRequest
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
            'title' => ['sometimes', 'required', 'string', 'min:3', 'max:150'],
            'subject' => ['sometimes', 'required', 'string', 'min:2', 'max:50'],
            'description' => ['sometimes', 'nullable', 'string', 'max:1000'],
            'start_time' => ['sometimes', 'required', 'date', 'after:now'],
            'duration_minutes' => ['sometimes', 'required', 'integer', 'min:15', 'max:480'],
            'quota' => ['sometimes', 'required', 'integer', 'min:1', 'max:100'],
            'price' => ['sometimes', 'required', 'integer', 'min:0', 'max:100000000'],
        ];
    }

    /**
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
