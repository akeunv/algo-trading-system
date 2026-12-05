namespace NotificationService;

public sealed record Toast(uint Id, string Package, DateTimeOffset CreatedAt, IReadOnlyList<string> Lines)
{
    public string Body => string.Join("\n", Lines.Skip(1));
}
