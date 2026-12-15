<?php

namespace App\Policies;

use App\Models\ClassSession;
use App\Models\User;

class ClassSessionPolicy
{
    public function create(User $user): bool
    {
        return $user->isApprovedTutor();
    }

    public function update(User $user, ClassSession $classSession): bool
    {
        return $classSession->tutor_id === $user->id
            && $classSession->storedStatus() !== 'cancelled'
            && $classSession->start_time->isFuture();
    }

    public function cancel(User $user, ClassSession $classSession): bool
    {
        return $classSession->tutor_id === $user->id;
    }

    public function viewParticipants(User $user, ClassSession $classSession): bool
    {
        return $user->isAdmin() || $classSession->tutor_id === $user->id;
    }
}
