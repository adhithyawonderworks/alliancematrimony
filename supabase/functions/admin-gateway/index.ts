import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';
import { removeUserFiles } from '../_shared/remove-user-files.ts';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, apikey, content-type, x-admin-api-key',
  'Access-Control-Allow-Methods': 'GET, POST, PATCH, DELETE, OPTIONS',
  'Content-Type': 'application/json',
  'Cache-Control': 'no-store',
};

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: corsHeaders });

// Profile fields an external admin app is allowed to view/edit. Keeping an
// explicit allow-list prevents the gateway from ever touching
// admin/service-role-only columns (is_verified, aadhar_verified, etc.) via a
// generic PATCH, even though this function already runs with the service key.
const ADMIN_EDITABLE_FIELDS = [
  'first_name',
  'last_name',
  'other_name',
  'job',
  'education',
  'place',
  'height_cm',
  'weight_kg',
  'religion',
  'caste',
  'mother_tongue',
  'facebook_link',
  'is_paid',
  'referral_credits',
] as const;

/// Selected website routes also allow confirmed statistics administrators.
Deno.serve(async (request) => {
  if (request.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });

  const adminApiKey = Deno.env.get('ADMIN_API_KEY');
  const providedKey = request.headers.get('x-admin-api-key');
  const supabaseUrl = Deno.env.get('SUPABASE_URL')!;
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
  const admin = createClient(supabaseUrl, serviceRoleKey);

  const url = new URL(request.url);
  const segments = url.pathname.replace(/^\/+|\/+$/g, '').split('/').slice(1);
  const resource = segments[0] ?? '';
  const resourceId = segments[1];
  const isProfileSearch = resource === 'profile-search' &&
    segments.length <= 2 && request.method === 'GET';
  const isProfileDeletion = resource === 'profile-search' &&
    segments.length === 2 && Boolean(resourceId) && request.method === 'DELETE';
  const isManualReferrals = resource === 'manual-referrers' &&
    ((segments.length === 1 && ['GET', 'POST'].includes(request.method)) ||
     (segments.length === 3 && Boolean(resourceId) &&
      segments[2] === 'revenue-code' && request.method === 'POST'));

  try {
    const hasTrustedServerKey = Boolean(adminApiKey && providedKey === adminApiKey);
    let actorId: string | null = null;
    if (!hasTrustedServerKey) {
      const authorization = request.headers.get('authorization') ?? '';
      const accessToken = authorization.match(/^Bearer\s+(.+)$/i)?.[1];
      if (!accessToken) return json({ error: 'Unauthorized' }, 401);

      const { data, error } = await admin.auth.getUser(accessToken);
      if (error || !data.user) {
        return json({ error: 'Admin access required' }, 403);
      }
      actorId = data.user.id;
      if (data.user.app_metadata?.admin !== true) {
        const origin = request.headers.get('origin') ?? '';
        if ((!isProfileSearch && !isProfileDeletion && !isManualReferrals) || !data.user.email_confirmed_at ||
            !['https://www.alliancematrimony.online', 'https://alliancematrimony.online'].includes(origin)) {
          return json({ error: 'Admin access required' }, 403);
        }
        const { data: allowed, error: allowedError } = await admin
          .from('website_statistics_admins')
          .select('user_id')
          .eq('user_id', data.user.id)
          .maybeSingle();
        if (allowedError) throw allowedError;
        if (!allowed) return json({ error: 'Admin access required' }, 403);
      }
    }

    if (isProfileSearch && !resourceId) {
      return await listUsers(admin, url.searchParams);
    }
    if (isProfileSearch && resourceId) {
      return await getProfile(admin, resourceId);
    }
    if (isProfileDeletion) {
      return await deleteProfileAccount(admin, resourceId, actorId);
    }
    if (resource === 'manual-referrers' && !resourceId && request.method === 'GET') {
      const { data, error } = await admin.rpc('list_manual_referrers');
      if (error) throw error;
      return json({ referrers: data });
    }
    if (resource === 'manual-referrers' && !resourceId && request.method === 'POST') {
      const body = await request.json();
      const name = typeof body.name === 'string' ? body.name.trim() : '';
      const phone = typeof body.phone === 'string' ? body.phone.trim() : '';
      const district = typeof body.district === 'string' ? body.district.trim() : '';
      const phoneDigits = phone.replace(/[^0-9]/g, '');
      if (!name || name.length > 100 || phone.length > 25 ||
          !/^\+?[0-9 ()-]+$/.test(phone) || phoneDigits.length < 6 || phoneDigits.length > 15 ||
          !district || district.length > 100) {
        return json({ error: 'Enter a name, phone number and district.' }, 400);
      }
      const { data, error } = await admin.rpc('create_manual_referrer_with_revenue_code', {
        p_name: name, p_phone: phone, p_district: district,
      });
      if (error) throw error;
      return json(data, 201);
    }
    if (isManualReferrals && resourceId && segments[2] === 'revenue-code') {
      if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(resourceId)) {
        return json({ error: 'Invalid referral ID.' }, 400);
      }
      const { data, error } = await admin.rpc('reset_manual_referral_revenue_code', {
        p_referrer_id: resourceId,
      });
      if (error) throw error;
      if (!data) return json({ error: 'Referral not found.' }, 404);
      return json({ revenue_code: data });
    }
    if (resource === 'users' && request.method === 'GET' && !resourceId) {
      return await listUsers(admin, url.searchParams);
    }
    if (resource === 'users' && request.method === 'GET' && resourceId) {
      return await getUser(admin, resourceId);
    }
    if (resource === 'users' && request.method === 'PATCH' && resourceId) {
      return await updateUser(admin, resourceId, await request.json());
    }
    if (resource === 'gender-requests' && request.method === 'GET') {
      return await listGenderRequests(admin);
    }
    if (resource === 'gender-requests' && request.method === 'PATCH' && resourceId) {
      return await reviewGenderRequest(admin, resourceId, await request.json());
    }
    if (resource === 'reports' && request.method === 'GET' && resourceId) {
      return await getReportPhoto(admin, resourceId);
    }
    if (resource === 'reports' && request.method === 'GET') {
      return await listReports(admin);
    }
    if (resource === 'blocks' && request.method === 'GET') {
      return await listBlockNotifications(admin);
    }
    if (resource === 'broadcast' && request.method === 'POST') {
      return await broadcast(admin, await request.json());
    }
    return json({ error: 'Not found' }, 404);
  } catch (error) {
    console.error('Admin gateway error', error);
    return json({ error: 'Internal error' }, 500);
  }
});


async function listGenderRequests(admin: ReturnType<typeof createClient>) {
  const { data: requests, error } = await admin
    .from('gender_change_requests')
    .select('id, user_id, current_gender, requested_gender, submitted_at')
    .eq('status', 'pending')
    .order('submitted_at', { ascending: true });
  if (error) throw error;
  const userIds = (requests ?? []).map((row) => row.user_id);
  if (userIds.length === 0) return json({ requests: [] });
  const { data: profiles, error: profileError } = await admin
    .from('matrimony_profiles')
    .select('user_id, first_name, last_name, email, phone')
    .in('user_id', userIds);
  if (profileError) throw profileError;
  const byId = new Map((profiles ?? []).map((profile) => [profile.user_id, profile]));
  return json({
    requests: (requests ?? []).map((row) => ({ ...row, member: byId.get(row.user_id) ?? null })),
  });
}

async function reviewGenderRequest(
  admin: ReturnType<typeof createClient>,
  requestId: string,
  body: { status?: string },
) {
  if (body.status !== 'approved' && body.status !== 'rejected') {
    return json({ error: 'status must be approved or rejected' }, 400);
  }
  const { data: row, error } = await admin
    .from('gender_change_requests')
    .select('id, user_id, requested_gender, status')
    .eq('id', requestId)
    .maybeSingle();
  if (error) throw error;
  if (!row || row.status !== 'pending') return json({ error: 'Request not found' }, 404);

  if (body.status === 'approved') {
    const { error: updateError } = await admin
      .from('matrimony_profiles')
      .update({
        gender: row.requested_gender,
        partner_gender: row.requested_gender === 'Male' ? 'Female' : 'Male',
      })
      .eq('user_id', row.user_id);
    if (updateError) throw updateError;
  }
  const { error: reviewError } = await admin
    .from('gender_change_requests')
    .update({ status: body.status, reviewed_at: new Date().toISOString() })
    .eq('id', requestId);
  if (reviewError) throw reviewError;
  return json({ success: true });
}

async function listReports(admin: ReturnType<typeof createClient>) {
  const { data: reports, error } = await admin
    .from('user_reports')
    .select('id, reporter_id, reported_user_id, reason, message, photo_path, created_at')
    .order('created_at', { ascending: false })
    .limit(100);
  if (error) throw error;

  const userIds = [...new Set((reports ?? []).flatMap((report) => [
    report.reporter_id,
    report.reported_user_id,
  ]))];
  if (userIds.length === 0) return json({ reports: [] });

  const { data: profiles, error: profileError } = await admin
    .from('matrimony_profiles')
    .select('user_id, first_name, last_name, email, phone')
    .in('user_id', userIds);
  if (profileError) throw profileError;
  const profileById = new Map((profiles ?? []).map((profile) => [profile.user_id, profile]));
  return json({
    reports: (reports ?? []).map((report) => ({
      ...report,
      reporter: profileById.get(report.reporter_id) ?? null,
      reported_user: profileById.get(report.reported_user_id) ?? null,
    })),
  });
}

async function getReportPhoto(admin: ReturnType<typeof createClient>, reportId: string) {
  const { data: report, error } = await admin.from('user_reports')
    .select('photo_path').eq('id', reportId).maybeSingle();
  if (error) throw error;
  if (!report?.photo_path) return json({ error: 'Photo report not found' }, 404);
  const { data, error: signedError } = await admin.storage
    .from('profile-photos').createSignedUrl(report.photo_path, 300);
  if (signedError) throw signedError;
  return json({ photo_url: data.signedUrl });
}

async function listBlockNotifications(admin: ReturnType<typeof createClient>) {
  const { data, error } = await admin
    .from('notifications')
    .select('id, title, body, data, created_at, is_read')
    .eq('type', 'user_blocked')
    .order('created_at', { ascending: false })
    .limit(100);
  if (error) throw error;
  return json({ notifications: data ?? [] });
}

async function listUsers(
  admin: ReturnType<typeof createClient>,
  params: URLSearchParams,
) {
  const page = Math.max(1, Number(params.get('page') ?? '1'));
  const pageSize = Math.min(100, Math.max(1, Number(params.get('pageSize') ?? '25')));
  const search = params.get('search')?.trim() ?? '';
  const from = (page - 1) * pageSize;
  const to = from + pageSize - 1;

  let query = admin
    .from('matrimony_profiles')
    .select(
      'user_id, profile_code, first_name, last_name, email, phone, is_paid, is_verified, referral_code, referral_count, created_at',
      { count: 'exact' },
    )
    .order('created_at', { ascending: false })
    .range(from, to);

  if (search) {
    const pattern = (value: string) =>
      `"%${value.replace(/\\/g, '\\\\').replace(/"/g, '\\"')}%"`;
    const filters = ['profile_code', 'first_name', 'last_name', 'email', 'phone']
      .map((field) => `${field}.ilike.${pattern(search)}`);
    const nameParts = search.split(/\s+/);
    if (nameParts.length > 1) {
      filters.push(
        `and(first_name.ilike.${pattern(nameParts[0])},last_name.ilike.${pattern(nameParts.slice(1).join(' '))})`,
      );
    }
    query = query.or(filters.join(','));
  }

  const { data, error, count } = await query;
  if (error) throw error;
  return json({ users: data, page, pageSize, total: count ?? 0 });
}

async function getProfile(admin: ReturnType<typeof createClient>, userId: string) {
  const { data: profile, error } = await admin
    .from('matrimony_profiles')
    .select('*')
    .eq('user_id', userId)
    .maybeSingle();
  if (error) throw error;
  if (!profile) return json({ error: 'User not found' }, 404);
  return json({ profile });
}

async function deleteProfileAccount(
  admin: ReturnType<typeof createClient>,
  userId: string,
  actorId: string | null,
) {
  if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(userId)) {
    return json({ error: 'Invalid profile ID' }, 400);
  }
  if (userId === actorId) return json({ error: 'You cannot delete your own account here' }, 403);

  const { data: target, error: targetError } = await admin.auth.admin.getUserById(userId);
  if (targetError) {
    if (targetError.status === 404) return json({ error: 'Account not found' }, 404);
    throw targetError;
  }
  if (!target.user) return json({ error: 'Account not found' }, 404);
  const [profile, statisticsAdmin, appAdmin] = await Promise.all([
    admin.from('matrimony_profiles').select('user_id').eq('user_id', userId).maybeSingle(),
    admin.from('website_statistics_admins').select('user_id').eq('user_id', userId).maybeSingle(),
    admin.from('admins').select('user_id').eq('user_id', userId).maybeSingle(),
  ]);
  if (profile.error) throw profile.error;
  if (statisticsAdmin.error) throw statisticsAdmin.error;
  if (appAdmin.error) throw appAdmin.error;
  if (!profile.data) return json({ error: 'Profile not found' }, 404);
  if (target.user.app_metadata?.admin === true || statisticsAdmin.data || appAdmin.data) {
    return json({ error: 'Administrator accounts cannot be deleted here' }, 403);
  }

  try {
    const { error: banError } = await admin.auth.admin.updateUserById(userId, { ban_duration: '876000h' });
    if (banError) throw banError;
    await removeUserFiles(admin, userId);
    const { error: deleteError } = await admin.auth.admin.deleteUser(userId);
    if (deleteError) throw deleteError;
  } catch (error) {
    console.error('Account deletion incomplete', error);
    return json({ error: 'Deletion incomplete. The account may be disabled or some files removed; retry or contact support.' }, 500);
  }
  return json({ message: 'Account deleted' });
}

async function getUser(admin: ReturnType<typeof createClient>, userId: string) {
  const { data: profile, error } = await admin
    .from('matrimony_profiles')
    .select('*')
    .eq('user_id', userId)
    .maybeSingle();
  if (error) throw error;
  if (!profile) return json({ error: 'User not found' }, 404);

  const { data: purchases } = await admin
    .from('premium_purchases')
    .select('*')
    .eq('user_id', userId)
    .order('purchased_at', { ascending: false });

  const { data: reports } = await admin
    .from('user_reports')
    .select('*')
    .eq('reported_user_id', userId)
    .order('created_at', { ascending: false });

  return json({ profile, purchases: purchases ?? [], reports: reports ?? [] });
}

async function updateUser(
  admin: ReturnType<typeof createClient>,
  userId: string,
  body: Record<string, unknown>,
) {
  const fields: Record<string, unknown> = {};
  for (const key of ADMIN_EDITABLE_FIELDS) {
    if (key in body) fields[key] = body[key];
  }
  if (Object.keys(fields).length === 0) {
    return json({ error: 'No editable fields provided' }, 400);
  }

  const { data, error } = await admin
    .from('matrimony_profiles')
    .update(fields)
    .eq('user_id', userId)
    .select('user_id')
    .maybeSingle();
  if (error) throw error;
  if (!data) return json({ error: 'User not found' }, 404);
  return json({ success: true });
}

async function broadcast(
  admin: ReturnType<typeof createClient>,
  body: { userIds?: string[]; title?: string; message?: string },
) {
  const title = String(body.title ?? '').trim();
  const message = String(body.message ?? '').trim();
  if (!title || !message) return json({ error: 'title and message are required' }, 400);

  let targetUserIds = body.userIds;
  if (!targetUserIds || targetUserIds.length === 0) {
    const { data, error } = await admin.from('matrimony_profiles').select('user_id');
    if (error) throw error;
    targetUserIds = (data ?? []).map((row) => row.user_id as string);
  }

  const rows = targetUserIds.map((userId) => ({
    user_id: userId,
    type: 'admin_broadcast',
    title,
    body: message,
    data: {},
  }));
  if (rows.length === 0) return json({ success: true, notified: 0 });

  const { error } = await admin.from('notifications').insert(rows);
  if (error) throw error;
  return json({ success: true, notified: rows.length });
}
