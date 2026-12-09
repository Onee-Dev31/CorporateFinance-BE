using CorporateFinance.API.Services;
using Microsoft.AspNetCore.Mvc.Filters;

namespace CorporateFinance.API.Helpers;

// ต้อง login และมีสิทธิ์ perm ในเมนูใดเมนูหนึ่งของ menuCodes ไม่อย่างนั้นตอบ 401 / 403
[AttributeUsage(AttributeTargets.Method)]
public class MenuPermissionAttribute(Perm perm, params string[] menuCodes) : Attribute, IAsyncActionFilter
{
    public async Task OnActionExecutionAsync(ActionExecutingContext context, ActionExecutionDelegate next)
    {
        var service = context.HttpContext.RequestServices.GetRequiredService<PermissionService>();
        var denied = await service.CheckAsync(context.HttpContext.User, perm, menuCodes);
        if (denied is not null)
        {
            context.Result = denied;
            return;
        }
        await next();
    }
}
