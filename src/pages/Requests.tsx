import { useEffect, useState } from "react";
import { Card } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";
import { Badge } from "@/components/ui/badge";
import { Dialog, DialogContent, DialogHeader, DialogTitle, DialogFooter, DialogTrigger } from "@/components/ui/dialog";
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from "@/components/ui/select";
import { Plus, CheckCircle2, RotateCcw, XCircle } from "lucide-react";
import { supabase } from "@/integrations/supabase/client";
import { toast } from "@/hooks/use-toast";
import { useAuth } from "@/lib/auth";

type Req = {
  id: string; job_id: string | null; mechanic_name: string | null; kind: string;
  item_name: string; qty: number; notes: string | null; status: string;
  created_at: string; returned_at: string | null;
};
type Job = { id: string; job_no: string; plate: string };

export default function Requests() {
  const { user, hasRole } = useAuth();
  const canApprove = hasRole("admin") || hasRole("reception") || hasRole("storekeeper") || hasRole("super_admin");
  const [rows, setRows] = useState<Req[]>([]);
  const [jobs, setJobs] = useState<Job[]>([]);
  const [open, setOpen] = useState(false);
  const [form, setForm] = useState({ job_id: "", kind: "part", item_name: "", qty: "1", notes: "" });

  const load = async () => {
    const [{ data: r }, { data: j }] = await Promise.all([
      supabase.from("part_requests").select("*").order("created_at", { ascending: false }),
      supabase.from("jobs").select("id, job_no, plate").in("status", ["diagnosis","diagnosed","parts","repair","approval"]).order("created_at", { ascending: false }),
    ]);
    setRows((r ?? []) as Req[]);
    setJobs((j ?? []) as Job[]);
  };
  useEffect(() => { load(); }, []);

  const submit = async () => {
    if (!form.item_name.trim()) { toast({ title: "Item name required", variant: "destructive" }); return; }
    const { error } = await supabase.from("part_requests").insert({
      job_id: form.job_id || null,
      kind: form.kind,
      item_name: form.item_name,
      qty: Number(form.qty || 1),
      notes: form.notes || null,
      mechanic_name: user?.displayName ?? null,
      requested_by: user?.id ?? null,
    });
    if (error) { toast({ title: "Failed", description: error.message, variant: "destructive" }); return; }
    toast({ title: "Request submitted" });
    setOpen(false);
    setForm({ job_id: "", kind: "part", item_name: "", qty: "1", notes: "" });
    load();
  };

  const setStatus = async (id: string, status: string) => {
    const patch: any = { status };
    if (status === "approved" || status === "issued") {
      patch.approved_by = user?.id ?? null;
      patch.approved_at = new Date().toISOString();
    }
    if (status === "returned") patch.returned_at = new Date().toISOString();
    const { error } = await supabase.from("part_requests").update(patch).eq("id", id);
    if (error) { toast({ title: "Failed", description: error.message, variant: "destructive" }); return; }
    toast({ title: `Marked ${status}` });
    load();
  };

  const badge = (s: string) => {
    if (s === "pending") return <Badge variant="secondary">Pending</Badge>;
    if (s === "approved") return <Badge className="bg-status-diagnosed text-primary-foreground">Approved</Badge>;
    if (s === "issued") return <Badge className="bg-gradient-primary text-primary-foreground">Issued</Badge>;
    if (s === "returned") return <Badge className="bg-success text-success-foreground">Returned</Badge>;
    if (s === "rejected") return <Badge className="bg-destructive text-destructive-foreground">Rejected</Badge>;
    return <Badge>{s}</Badge>;
  };

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h1 className="text-2xl font-bold tracking-tight">Parts & Tools Requests</h1>
          <p className="text-sm text-muted-foreground">Mechanics request items for a job · reception/storekeeper approves and tracks returns.</p>
        </div>
        <Dialog open={open} onOpenChange={setOpen}>
          <DialogTrigger asChild><Button className="bg-gradient-primary"><Plus className="h-4 w-4 mr-2" />New request</Button></DialogTrigger>
          <DialogContent>
            <DialogHeader><DialogTitle>Request part or tool</DialogTitle></DialogHeader>
            <div className="grid gap-3 py-2">
              <div>
                <Label>Job</Label>
                <Select value={form.job_id} onValueChange={v => setForm({ ...form, job_id: v })}>
                  <SelectTrigger><SelectValue placeholder="Pick active job" /></SelectTrigger>
                  <SelectContent>{jobs.map(j => <SelectItem key={j.id} value={j.id}>{j.job_no} — {j.plate}</SelectItem>)}</SelectContent>
                </Select>
              </div>
              <div className="grid grid-cols-2 gap-3">
                <div>
                  <Label>Kind</Label>
                  <Select value={form.kind} onValueChange={v => setForm({ ...form, kind: v })}>
                    <SelectTrigger><SelectValue /></SelectTrigger>
                    <SelectContent>
                      <SelectItem value="part">Part</SelectItem>
                      <SelectItem value="tool">Tool</SelectItem>
                    </SelectContent>
                  </Select>
                </div>
                <div><Label>Quantity</Label><Input type="number" value={form.qty} onChange={e => setForm({ ...form, qty: e.target.value })} /></div>
              </div>
              <div><Label>Item</Label><Input value={form.item_name} onChange={e => setForm({ ...form, item_name: e.target.value })} placeholder="e.g. Brake pad front" /></div>
              <div><Label>Notes</Label><Textarea rows={2} value={form.notes} onChange={e => setForm({ ...form, notes: e.target.value })} /></div>
            </div>
            <DialogFooter><Button onClick={submit} className="bg-gradient-primary">Submit</Button></DialogFooter>
          </DialogContent>
        </Dialog>
      </div>

      <Card>
        <table className="w-full text-sm">
          <thead><tr className="border-b text-left text-xs uppercase text-muted-foreground">
            <th className="p-3">When</th><th className="p-3">Mechanic</th><th className="p-3">Kind</th>
            <th className="p-3">Item</th><th className="p-3 text-right">Qty</th><th className="p-3">Status</th>
            {canApprove && <th className="p-3 text-right">Action</th>}
          </tr></thead>
          <tbody>
            {rows.length === 0 ? (
              <tr><td colSpan={canApprove ? 7 : 6} className="p-6 text-center text-muted-foreground">No requests yet.</td></tr>
            ) : rows.map(r => (
              <tr key={r.id} className="border-b last:border-0">
                <td className="p-3 text-xs text-muted-foreground">{new Date(r.created_at).toLocaleString("en-GB")}</td>
                <td className="p-3">{r.mechanic_name ?? "—"}</td>
                <td className="p-3 capitalize">{r.kind}</td>
                <td className="p-3 font-medium">{r.item_name}<div className="text-xs text-muted-foreground">{r.notes ?? ""}</div></td>
                <td className="p-3 text-right">{r.qty}</td>
                <td className="p-3">{badge(r.status)}</td>
                {canApprove && (
                  <td className="p-3 text-right space-x-1">
                    {r.status === "pending" && <>
                      <Button size="sm" variant="outline" onClick={() => setStatus(r.id, "approved")}><CheckCircle2 className="h-3 w-3 mr-1" />Approve</Button>
                      <Button size="sm" variant="outline" onClick={() => setStatus(r.id, "rejected")}><XCircle className="h-3 w-3 mr-1" />Reject</Button>
                    </>}
                    {r.status === "approved" && <Button size="sm" className="bg-gradient-primary" onClick={() => setStatus(r.id, "issued")}>Mark issued</Button>}
                    {r.status === "issued" && r.kind === "tool" && <Button size="sm" variant="outline" onClick={() => setStatus(r.id, "returned")}><RotateCcw className="h-3 w-3 mr-1" />Returned</Button>}
                  </td>
                )}
              </tr>
            ))}
          </tbody>
        </table>
      </Card>
    </div>
  );
}
