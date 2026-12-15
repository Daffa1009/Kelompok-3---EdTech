<?php

namespace App\Console\Commands;

use App\Models\User;
use Illuminate\Console\Command;

class VerifyTutorCommand extends Command
{
    protected $signature = 'ajarin:tutor {email} {action : approve atau reject} {--reason=}';

    protected $description = 'Setujui atau tolak pengajuan tutor secara manual';

    public function handle(): int
    {
        $email = (string) $this->argument('email');
        $action = (string) $this->argument('action');
        $reason = trim((string) $this->option('reason'));

        if (! in_array($action, ['approve', 'reject'], true)) {
            $this->error('Aksi harus approve atau reject.');

            return self::FAILURE;
        }

        if ($action === 'reject' && $reason === '') {
            $this->error('Alasan penolakan wajib diisi lewat --reason.');

            return self::FAILURE;
        }

        $tutor = User::query()->where('email', $email)->first();

        if ($tutor === null || ! $tutor->isTutor()) {
            $this->error("Tutor dengan email {$email} tidak ditemukan.");

            return self::FAILURE;
        }

        if ($action === 'approve') {
            $tutor->update([
                'tutor_status' => User::TUTOR_APPROVED,
                'rejection_reason' => null,
                'verified_at' => now(),
                'verified_by' => null,
            ]);
            $this->info("Tutor {$email} disetujui.");
        } else {
            $tutor->update([
                'tutor_status' => User::TUTOR_REJECTED,
                'rejection_reason' => $reason,
                'verified_at' => null,
                'verified_by' => null,
            ]);
            $this->info("Tutor {$email} ditolak: {$reason}");
        }

        return self::SUCCESS;
    }
}
