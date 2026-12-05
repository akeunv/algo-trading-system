namespace NotificationService;

/// <summary>Accepts a toast only when it comes from the source package, is fresh, and is newer
/// than the toast accepted last. Comparing creation times, not only ids, keeps an earlier toast
/// from being accepted again when a later one is removed and the earlier one is the newest once
/// more.</summary>
public sealed class ToastFilter(string sourcePackage, TimeSpan freshnessWindow, TimeProvider clock)
{
    private Toast? lastAccepted;

    public bool TryAccept(Toast toast)
    {
        bool isNew = toast.Package == sourcePackage
            && IsAfterLastAccepted(toast)
            && toast.CreatedAt + freshnessWindow >= clock.GetUtcNow();

        if (isNew)
        {
            lastAccepted = toast;
        }

        return isNew;
    }

    private bool IsAfterLastAccepted(Toast toast)
        => lastAccepted is null
        || toast.CreatedAt > lastAccepted.CreatedAt
        || (toast.CreatedAt == lastAccepted.CreatedAt && toast.Id != lastAccepted.Id);
}
