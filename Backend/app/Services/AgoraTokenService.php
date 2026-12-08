<?php

namespace App\Services;

use App\Exceptions\ApiException;
use App\Models\ClassSession;
use App\Models\User;

require_once __DIR__.'/Agora/Util.php';
require_once __DIR__.'/Agora/AccessToken2.php';
require_once __DIR__.'/Agora/RtcTokenBuilder2.php';

/**
 * Membuat token RTC Agora di server.
 *
 * Token builder yang dipakai adalah salinan resmi dari repositori Agora Tools
 * (`DynamicKey/AgoraDynamicKey/php`), lihat `app/Services/Agora/`.
 * App Certificate hanya dibaca dari config (`Backend/.env`).
 */
class AgoraTokenService
{
    /**
     * @return array{
     *     app_id: string,
     *     token: string,
     *     channel_name: string,
     *     uid: int,
     *     expires_at: string,
     *     session_ends_at: string
     * }
     */
    public function buildFor(ClassSession $session, User $user): array
    {
        $appId = trim((string) config('services.agora.app_id'));
        $certificate = trim((string) config('services.agora.app_certificate'));

        if ($appId === '' || $certificate === '') {
            throw new ApiException(
                'Layanan video belum dikonfigurasi. Isi AGORA_APP_ID dan AGORA_APP_CERTIFICATE di Backend/.env.',
                'video_unavailable',
                503,
            );
        }

        $channelName = 'ajarin-'.$session->id;
        $sessionEndsAt = $session->start_time
            ->copy()
            ->addMinutes($session->duration_minutes);
        $expiresAt = $sessionEndsAt->copy()->addMinutes(15);

        $expiresIn = max(1, $expiresAt->getTimestamp() - now()->getTimestamp());

        $token = \RtcTokenBuilder2::buildTokenWithUid(
            $appId,
            $certificate,
            $channelName,
            (int) $user->id,
            \RtcTokenBuilder2::ROLE_PUBLISHER,
            $expiresIn,
        );

        if ($token === '') {
            throw new ApiException(
                'Gagal membuat token video. Periksa konfigurasi Agora.',
                'video_unavailable',
                503,
            );
        }

        return [
            'app_id' => $appId,
            'token' => $token,
            'channel_name' => $channelName,
            'uid' => (int) $user->id,
            'expires_at' => $expiresAt->toIso8601String(),
            'session_ends_at' => $sessionEndsAt->toIso8601String(),
        ];
    }
}
