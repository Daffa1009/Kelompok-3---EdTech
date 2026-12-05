<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\UploadAvatarRequest;
use App\Http\Resources\UserResource;
use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\Storage;

class AvatarController extends Controller
{
    /**
     * Unggah atau ganti foto profil user yang sedang login.
     */
    public function store(UploadAvatarRequest $request): JsonResponse
    {
        $user = $request->user();
        $oldPath = $user->avatar_path;
        $newPath = $request->file('avatar')->store('avatars', 'local');

        $user->forceFill(['avatar_path' => $newPath])->save();

        if ($oldPath && $oldPath !== $newPath) {
            Storage::disk('local')->delete($oldPath);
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
            Storage::disk('local')->delete($oldPath);
        }

        return response()->json([
            'data' => (new UserResource($user->fresh()))->resolve(),
        ]);
    }

    /**
     * Sajikan foto profil dari disk privat agar bisa dimuat lintas origin.
     */
    public function show(User $user): Response
    {
        $path = $user->avatar_path;
        $disk = Storage::disk('local');

        if (! $path || ! $disk->exists($path)) {
            abort(404);
        }

        $mime = $disk->mimeType($path) ?: $this->fallbackMimeFor($path);

        return response($disk->get($path), 200, [
            'Content-Type' => $mime,
            'Cache-Control' => 'public, max-age=31536000',
        ]);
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
