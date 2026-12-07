<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\UploadAvatarRequest;
use App\Http\Resources\UserResource;
use App\Models\User;
use Illuminate\Contracts\Filesystem\Filesystem;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\Storage;

class AvatarController extends Controller
{
    /**
     * Disk utama untuk file foto profil baru.
     */
    private const AVATAR_DISK = 'public';

    /**
     * Unggah atau ganti foto profil user yang sedang login.
     */
    public function store(UploadAvatarRequest $request): JsonResponse
    {
        $user = $request->user();
        $oldPath = $user->avatar_path;
        $newPath = $request->file('avatar')->store('avatars', self::AVATAR_DISK);

        $user->forceFill(['avatar_path' => $newPath])->save();

        if ($oldPath && $oldPath !== $newPath) {
            $this->deleteStoredAvatar($oldPath, $newPath);
        }

        return response()->json([
            'data' => (new UserResource($user->fresh()))->resolve(),
        ]);
    }

    /**
     * Hapus foto profil user yang sedang login.
     */
    public function destroy(Request $request): JsonResponse
    {
        $user = $request->user();
        $oldPath = $user->avatar_path;

        $user->forceFill(['avatar_path' => null])->save();

        if ($oldPath) {
            $this->deleteStoredAvatar($oldPath);
        }

        return response()->json([
            'data' => (new UserResource($user->fresh()))->resolve(),
        ]);
    }

    /**
     * Sajikan foto profil dengan CORS dan cache yang aman untuk Flutter web.
     *
     * File baru disimpan di disk `public`. File lama (sebelum migrasi disk)
     * tetap dibaca dari disk `local` agar avatar pengguna tidak hilang.
     */
    public function show(User $user): Response
    {
        $path = $user->avatar_path;

        if (! $path) {
            abort(404);
        }

        $disk = $this->diskFor($path);

        if (! $disk) {
            abort(404);
        }

        $mime = $disk->mimeType($path) ?: $this->fallbackMimeFor($path);

        return response($disk->get($path), 200, [
            'Content-Type' => $mime,
            'Cache-Control' => 'public, max-age=31536000',
        ]);
    }

    /**
     * Cari disk yang benar-benar menyimpan file avatar.
     */
    private function diskFor(string $path): ?Filesystem
    {
        foreach ([self::AVATAR_DISK, 'local'] as $name) {
            $disk = Storage::disk($name);

            if ($disk->exists($path)) {
                return $disk;
            }
        }

        return null;
    }

    /**
     * Hapus file avatar dari semua disk tanpa menyentuh path pengganti.
     */
    private function deleteStoredAvatar(string $path, ?string $exceptPath = null): void
    {
        if ($path === $exceptPath) {
            return;
        }

        foreach ([self::AVATAR_DISK, 'local'] as $name) {
            $disk = Storage::disk($name);

            if ($disk->exists($path)) {
                $disk->delete($path);
            }
        }
    }

    private function fallbackMimeFor(string $path): string
    {
        return match (strtolower(pathinfo($path, PATHINFO_EXTENSION))) {
            'jpg', 'jpeg' => 'image/jpeg',
            'png' => 'image/png',
            'webp' => 'image/webp',
            default => 'application/octet-stream',
        };
    }
}
