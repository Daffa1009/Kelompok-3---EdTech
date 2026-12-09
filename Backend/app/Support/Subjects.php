<?php

namespace App\Support;

/**
 * Satu-satunya sumber daftar mata pelajaran yang boleh dipilih user.
 *
 * Nilai disimpan apa adanya (huruf besar) di tabel user_subjects. Alias dipakai
 * hanya untuk mencocokkan data sesi lama yang ditulis bebas, misalnya
 * "Bahasa Inggris" atau "Matematika".
 */
class Subjects
{
    /**
     * @var list<string>
     */
    public const VALUES = [
        'MATEMATIKA',
        'B. INGGRIS',
        'FISIKA',
        'KIMIA',
        'CODING',
    ];

    /**
     * Alias yang sudah dinormalisasi menuju nilai kanonik.
     *
     * @var array<string, string>
     */
    private const ALIASES = [
        'MATEMATIKA' => 'MATEMATIKA',
        'MATEMATIK' => 'MATEMATIKA',
        'MATH' => 'MATEMATIKA',
        'B INGGRIS' => 'B. INGGRIS',
        'BAHASA INGGRIS' => 'B. INGGRIS',
        'INGGRIS' => 'B. INGGRIS',
        'ENGLISH' => 'B. INGGRIS',
        'FISIKA' => 'FISIKA',
        'KIMIA' => 'KIMIA',
        'CODING' => 'CODING',
        'PEMROGRAMAN' => 'CODING',
        'PROGRAMMING' => 'CODING',
    ];

    /**
     * Rapikan teks mapel agar perbandingan tidak peka huruf besar, spasi,
     * dan tanda baca.
     */
    public static function normalize(?string $subject): string
    {
        $value = mb_strtoupper(trim((string) $subject));
        $value = preg_replace('/[^A-Z0-9 ]+/u', ' ', $value) ?? $value;
        $value = preg_replace('/\s+/u', ' ', $value) ?? $value;

        return trim($value);
    }

    /**
     * Ubah mapel bebas menjadi salah satu nilai kanonik bila dikenali.
     */
    public static function canonical(?string $subject): ?string
    {
        return self::ALIASES[self::normalize($subject)] ?? null;
    }

    /**
     * Cek apakah mapel sesi cocok dengan salah satu nilai kanonik.
     *
     * @param  list<string>  $canonicalValues
     */
    public static function matches(?string $subject, array $canonicalValues): bool
    {
        $canonical = self::canonical($subject);

        return $canonical !== null && in_array($canonical, $canonicalValues, true);
    }

    /**
     * Semua alias (dalam bentuk ternormalisasi) untuk nilai kanonik tertentu.
     * Dipakai untuk menyusun urutan rekomendasi di database.
     *
     * @param  list<string>  $canonicalValues
     * @return list<string>
     */
    public static function aliasesFor(array $canonicalValues): array
    {
        $aliases = [];

        foreach (self::ALIASES as $alias => $canonical) {
            if (in_array($canonical, $canonicalValues, true)) {
                $aliases[] = $alias;
            }
        }

        return array_values(array_unique($aliases));
    }
}
