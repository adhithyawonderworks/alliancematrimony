import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';
import { removeUserFiles } from '../_shared/remove-user-files.ts';

const url = Deno.env.get('SUPABASE_URL');
const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
if (!url || !serviceKey) throw new Error('Account deletion worker is not configured');

const admin = createClient(url, serviceKey, {
  auth: { autoRefreshToken: false, persistSession: false },
});
Deno.serve(async (request) => {
  if (request.method !== 'POST') return new Response('Method not allowed', { status: 405 });
  const secret = request.headers.get('x-deletion-job-secret');
  if (!secret) return new Response('Unauthorized', { status: 401 });
  const { data: valid, error: secretError } = await admin.rpc('valid_account_deletion_job_secret', {
    candidate: secret,
  });
  if (secretError) {
    console.error('Unable to verify deletion job secret', secretError);
    return new Response('Unable to verify job authorization', { status: 500 });
  }
  if (valid !== true) return new Response('Unauthorized', { status: 401 });

  const { data: requests, error: claimError } = await admin.rpc('claim_due_account_deletions');
  if (claimError) {
    console.error('Unable to claim deletion requests', claimError);
    return new Response('Unable to claim deletion requests', { status: 500 });
  }

  let failures = 0;
  for (const item of requests) {
    try {
      const { data: userData, error: userError } = await admin.auth.admin.getUserById(item.deletion_target_id);
      if (userError && userError.status !== 404) throw userError;
      if (!userData?.user && !userError) throw new Error('Account lookup returned no user');
      if (userData?.user) {
        const { error: banError } = await admin.auth.admin.updateUserById(item.deletion_target_id, {
          ban_duration: '876000h',
        });
        if (banError) throw banError;
      }
      await removeUserFiles(admin, item.deletion_target_id);
      if (userData?.user) {
        const { error: deleteError } = await admin.auth.admin.deleteUser(item.deletion_target_id);
        if (deleteError && deleteError.status !== 404) throw deleteError;
      }
      const { error: completeError } = await admin.from('account_deletion_requests').update({
        completed_at: new Date().toISOString(),
        processing_started_at: null,
        last_error: null,
        deletion_target_id: null,
        email: '',
        contact_name: '',
        contact_email: '',
        phone: '',
        profile_id: '',
        reason: '',
      }).eq('id', item.id);
      if (completeError) throw completeError;
    } catch (error) {
      failures++;
      console.error(`Account deletion failed for request ${item.id}`, error);
      const { error: updateError } = await admin.from('account_deletion_requests').update({
        processing_started_at: null,
        last_error: 'Automatic deletion failed; see function logs.',
      }).eq('id', item.id);
      if (updateError) console.error(`Unable to release deletion request ${item.id}`, updateError);
    }
  }
  return Response.json({ processed: requests.length, failures }, { status: failures ? 500 : 200 });
});
