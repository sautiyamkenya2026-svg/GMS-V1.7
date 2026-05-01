import { useEffect, useState } from "react";
import { Card } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Badge } from "@/components/ui/badge";
import { Dialog, DialogContent, DialogHeader, DialogTitle, DialogFooter, DialogTrigger } from "@/components/ui/dialog";
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from "@/components/ui/select";
import { Plus, ShieldCheck, ShieldAlert } from "lucide-react";
import { supabase } from "@/integrations/supabase/client";
import { toast } from "@/hooks/use-toast";
import { useAuth, type Role } from "@/lib/auth";

type Profile = { id: string; email: string | null; display_name: string | null };
type RoleRow = { user_id: string; role: Role };

export default function Users() {
  const { hasRole, user } = useAuth();
  const isSuper = hasRole("super_admin");
  const isAdmin = hasRole("admin") || isSuper;
  const [profiles, setProfiles] = useState<Profile[]>([]);
  const [roles, setRoles] = useState<RoleRow[]>([]);
  const [open, setOpen] = useState(false);
  const [form, setForm] = useState({ email: "", password: "", display_name: "", role: "reception" as Role });
  const [geminiKey, setGeminiKey] = useState("");
  const [keyLoaded, setKeyLoaded] = useState(false);
  const [showKey, setShowKey] = useState(false);
  const [savingKey, setSavingKey] = useState(false);

  const load = async () => {
    const [{ data: p }, { data: r }] = await Promise.all([
      supabase.from("profiles").select("id, email, display_name"),
      supabase.from("user_roles").select("user_id, role"),
    ]);
    setProfiles((p ?? []) as Profile[]);
    setRoles((r ?? []) as RoleRow[]);
  };
  useEffect(() => { load(); }, []);

  // Load the Gemini API key (only super_admin RLS allows this row).
  useEffect(() => {
    if (!isSuper) return;
    (async () => {
      const { data } = await supabase.from("app_settings").select("value").eq("key", "gemini_api_key").maybeSingle();
      setGeminiKey(data?.value ?? "");
      setKeyLoaded(true);
    })();
  }, [isSuper]);

  const saveKey = async () => {
    setSavingKey(true);
    const { error } = await supabase.from("app_settings").upsert({ key: "gemini_api_key", value: geminiKey.trim() });
    setSavingKey(false);
    if (error) { toast({ title: "Save failed", description: error.message, variant: "destructive" }); return; }
    toast({ title: "Gemini API key updated" });
  };

  // Roles selectable: super_admin only by super_admin
  const allRoles: Role[] = ["reception", "mechanic", "storekeeper", "gateman", "admin", ...(isSuper ? ["super_admin" as Role] : [])];

  // Filter visible users: hide super_admins from normal admins
  const visible = profiles.filter(p => {
    const userRoles = roles.filter(r => r.user_id === p.id).map(r => r.role);
    if (!isSuper && userRoles.includes("super_admin")) return false;
    return true;
  });

  const create = async () => {
    if (!form.email || !form.password) { toast({ title: "Email and password required", variant: "destructive" }); return; }
    if (form.role === "super_admin" && !isSuper) { toast({ title: "Forbidden", variant: "destructive" }); return; }
    // Sign-up flow (creates auth user). Email confirmation is required by default per security.
    const { data, error } = await supabase.auth.signUp({
      email: form.email,
      password: form.password,
      options: { data: { display_name: form.display_name || form.email } },
    });
    if (error) { toast({ title: "Create failed", description: error.message, variant: "destructive" }); return; }
    const newId = data.user?.id;
    if (newId && form.role !== "reception") {
      // Default trigger gives reception. Add the requested role on top (or in place).
      await supabase.from("user_roles").insert({ user_id: newId, role: form.role });
    }
    toast({ title: "User created", description: "They will need to confirm their email before signing in." });
    setOpen(false);
    setForm({ email: "", password: "", display_name: "", role: "reception" });
    setTimeout(load, 800);
  };

  const addRole = async (userId: string, role: Role) => {
    if (role === "super_admin" && !isSuper) return;
    const { error } = await supabase.from("user_roles").insert({ user_id: userId, role });
    if (error) { toast({ title: "Failed", description: error.message, variant: "destructive" }); return; }
    toast({ title: "Role added" });
    load();
  };

  const removeRole = async (userId: string, role: Role) => {
    if (role === "super_admin" && !isSuper) return;
    const { error } = await supabase.from("user_roles").delete().eq("user_id", userId).eq("role", role);
    if (error) { toast({ title: "Failed", description: error.message, variant: "destructive" }); return; }
    toast({ title: "Role removed" });
    load();
  };

  if (!isAdmin) {
    return (
      <Card className="p-8 text-center">
        <ShieldAlert className="h-10 w-10 mx-auto text-destructive mb-2" />
        <p className="font-semibold">Restricted</p>
        <p className="text-sm text-muted-foreground">Only admins can access user management.</p>
      </Card>
    );
  }

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="text-2xl font-bold tracking-tight flex items-center gap-2">
            User Management
            {isSuper && <Badge className="bg-amber-500 text-amber-950"><ShieldCheck className="h-3 w-3 mr-1" />Super Admin</Badge>}
          </h1>
          <p className="text-sm text-muted-foreground">Add staff and assign roles. {isSuper ? "You can create other super admins and admins." : "Admins can create reception, mechanic, storekeeper, and gateman accounts."}</p>
        </div>
        <Dialog open={open} onOpenChange={setOpen}>
          <DialogTrigger asChild><Button className="bg-gradient-primary"><Plus className="h-4 w-4 mr-2" />Add user</Button></DialogTrigger>
          <DialogContent>
            <DialogHeader><DialogTitle>Create user</DialogTitle></DialogHeader>
            <div className="grid gap-3 py-2">
              <div><Label>Display name</Label><Input value={form.display_name} onChange={e => setForm({ ...form, display_name: e.target.value })} /></div>
              <div><Label>Email</Label><Input type="email" value={form.email} onChange={e => setForm({ ...form, email: e.target.value })} /></div>
              <div><Label>Temporary password</Label><Input type="password" value={form.password} onChange={e => setForm({ ...form, password: e.target.value })} /></div>
              <div>
                <Label>Role</Label>
                <Select value={form.role} onValueChange={(v: Role) => setForm({ ...form, role: v })}>
                  <SelectTrigger><SelectValue /></SelectTrigger>
                  <SelectContent>{allRoles.map(r => <SelectItem key={r} value={r} className="capitalize">{r.replace("_"," ")}</SelectItem>)}</SelectContent>
                </Select>
              </div>
              <p className="text-xs text-muted-foreground">User will receive a confirmation email and must confirm before signing in.</p>
            </div>
            <DialogFooter><Button onClick={create} className="bg-gradient-primary">Create</Button></DialogFooter>
          </DialogContent>
        </Dialog>
      </div>

      {isSuper && (
        <Card className="p-5 border-amber-500/40">
          <div className="flex items-center gap-2 mb-3">
            <ShieldCheck className="h-4 w-4 text-amber-500" />
            <h3 className="font-semibold">Gemini API Key <span className="text-xs text-muted-foreground font-normal">(super admin only)</span></h3>
          </div>
          <p className="text-xs text-muted-foreground mb-3">
            Used by Tronix when Lovable AI is rate-limited. Stored in the database — change it here anytime, no redeploy required.
          </p>
          <div className="flex flex-col sm:flex-row gap-2">
            <Input
              type={showKey ? "text" : "password"}
              value={geminiKey}
              onChange={(e) => setGeminiKey(e.target.value)}
              placeholder={keyLoaded ? "AIza..." : "Loading..."}
              className="font-mono text-xs"
            />
            <Button variant="outline" type="button" onClick={() => setShowKey(s => !s)}>
              {showKey ? "Hide" : "Show"}
            </Button>
            <Button onClick={saveKey} disabled={savingKey || !geminiKey.trim()} className="bg-gradient-primary">
              {savingKey ? "Saving..." : "Save key"}
            </Button>
          </div>
        </Card>
      )}

      <Card>
        <table className="w-full text-sm">
          <thead><tr className="border-b text-left text-xs uppercase text-muted-foreground">
            <th className="p-3">Name</th><th className="p-3">Email</th><th className="p-3">Roles</th><th className="p-3 text-right">Add role</th>
          </tr></thead>
          <tbody>
            {visible.length === 0 ? <tr><td colSpan={4} className="p-6 text-center text-muted-foreground">No users.</td></tr>
              : visible.map(p => {
                const userRoles = roles.filter(r => r.user_id === p.id).map(r => r.role);
                return (
                  <tr key={p.id} className="border-b last:border-0">
                    <td className="p-3 font-medium">{p.display_name ?? "—"}</td>
                    <td className="p-3 text-muted-foreground">{p.email ?? "—"}</td>
                    <td className="p-3 space-x-1">
                      {userRoles.length === 0 && <Badge variant="secondary">none</Badge>}
                      {userRoles.map(r => (
                        <Badge key={r} variant="secondary" className="capitalize cursor-pointer hover:bg-destructive/20"
                          onClick={() => removeRole(p.id, r)} title="Click to remove">
                          {r.replace("_"," ")} ✕
                        </Badge>
                      ))}
                    </td>
                    <td className="p-3 text-right">
                      <Select onValueChange={(v: Role) => addRole(p.id, v)}>
                        <SelectTrigger className="w-40 ml-auto"><SelectValue placeholder="+ add role" /></SelectTrigger>
                        <SelectContent>
                          {allRoles.filter(r => !userRoles.includes(r)).map(r => (
                            <SelectItem key={r} value={r} className="capitalize">{r.replace("_"," ")}</SelectItem>
                          ))}
                        </SelectContent>
                      </Select>
                    </td>
                  </tr>
                );
              })}
          </tbody>
        </table>
      </Card>
    </div>
  );
}
