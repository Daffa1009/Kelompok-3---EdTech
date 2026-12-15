<?php

namespace App\Console\Commands;

use App\Models\User;
use Illuminate\Console\Command;

class EnsureAdminCommand extends Command
{
    protected $signature = 'ajarin:ensure-admin';

    protected $description = 'Pastikan akun admin dari ADMIN_EMAIL, ADMIN_PASSWORD, dan ADMIN_NAME tersedia';

    public function handle(): int
    {
        $email = trim((string) env('ADMIN_EMAIL', ''));
        $password = (string) env('ADMIN_PASSWORD', '');
        $name = trim((string) env('ADMIN_NAME', 'Admin Ajarin'));

        if ($email === '' || $password === '') {
            $this->warn('ADMIN_EMAIL/ADMIN_PASSWORD belum diisi; pembuatan admin dilewati.');

            return self::SUCCESS;
        }

        $user = User::query()->where('email', $email)->first();

        if ($user !== null) {
            if (! $user->isAdmin()) {
                $user->update(['role' => User::ROLE_ADMIN]);
                $this->info("Akun {$email} dipromosikan menjadi admin.");
            } else {
                $this->info("Akun admin {$email} sudah tersedia.");
            }

            return self::SUCCESS;
        }

        User::create([
            'name' => $name !== '' ? $name : 'Admin Ajarin',
            'email' => $email,
            'password' => $password,
            'role' => User::ROLE_ADMIN,
            'tutor_status' => null,
            'email_verified_at' => now(),
        ]);

        $this->info("Akun admin {$email} berhasil dibuat.");

        return self::SUCCESS;
    }
}
