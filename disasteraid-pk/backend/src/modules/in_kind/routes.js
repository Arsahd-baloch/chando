// 

const express = require('express');
const router = express.Router();
const db = require('../../config/db');
const auth = require('../../middleware/auth');
const Joi = require('joi');
const { createNotification } = require('../../utils/notify');
const { logAction } = require('../../utils/audit'); // ← ADDED

// ─── Validation Schemas ───────────────────────────────────────────────────────

const createSchema = Joi.object({
    title: Joi.string().min(3).max(100).required(),
    description: Joi.string().max(500).allow('', null),
    image_url: Joi.string().uri().required(),
    location: Joi.string().max(200).required(),
    latitude: Joi.number().min(-90).max(90).allow(null),
    longitude: Joi.number().min(-180).max(180).allow(null),
    expires_at: Joi.date().iso().min('now').allow(null),
});

const requestSchema = Joi.object({
    message: Joi.string().max(300).allow('', null),
    share_phone: Joi.boolean().default(false),
    share_email: Joi.boolean().default(false),
    shared_phone: Joi.string().allow('', null),
    shared_email: Joi.string().email().allow('', null),
});

// ─── DONOR ROUTES ─────────────────────────────────────────────────────────────

// POST /api/in-kind
router.post('/', auth('donor'), async (req, res, next) => {
    const { error, value } = createSchema.validate(req.body);
    if (error) return res.fail(error.details[0].message, 400);

    try {
        const result = await db.query(
            `INSERT INTO in_kind_donations
         (donor_id, title, description, image_url, location, latitude, longitude, expires_at, status)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, 'available')
       RETURNING *`,
            [
                req.user.id,
                value.title,
                value.description || null,
                value.image_url,
                value.location,
                value.latitude || null,
                value.longitude || null,
                value.expires_at || null,
            ]
        );

        // ── AUDIT LOG ──────────────────────────────────────────────────────────
        await logAction({
            adminId: req.user.id,         // donor acting as the subject
            action: 'CREATE_IN_KIND',
            targetType: 'in_kind',
            targetId: result.rows[0].id,
            oldValue: null,
            newValue: {
                title: value.title,
                location: value.location,
                status: 'available',
            },
            reason: null,
            req,
        });
        // ──────────────────────────────────────────────────────────────────────

        res.success(result.rows[0], 201);
    } catch (e) {
        next(e);
    }
});

// GET /api/in-kind/nearby
router.get('/nearby', async (req, res, next) => {
    try {
        const { lat, lng, radius = 50 } = req.query;
        if (!lat || !lng) return res.fail('Latitude and longitude required', 400);

        const result = await db.query(
            `SELECT d.*, u.name as donor_name,
              ST_Distance(d.geom, ST_SetSRID(ST_MakePoint($2, $1), 4326)::geography) / 1000 AS distance_km
       FROM in_kind_donations d
       JOIN users u ON u.id = d.donor_id
       WHERE d.status = 'available'
         AND ST_DWithin(d.geom::geography, ST_SetSRID(ST_MakePoint($2, $1), 4326)::geography, $3 * 1000)
       ORDER BY distance_km ASC
       LIMIT 50`,
            [lat, lng, radius]
        );
        res.success(result.rows);
    } catch (e) {
        next(e);
    }
});

// GET /api/in-kind/my
router.get('/my', auth('donor'), async (req, res, next) => {
    try {
        const result = await db.query(
            `SELECT d.*,
              u.name  AS claimed_by_name,
              u.email AS claimed_by_email,
              u.phone AS claimed_by_phone,
              (SELECT COUNT(*) FROM in_kind_requests r
               WHERE r.donation_id = d.id AND r.status = 'pending') AS pending_requests
       FROM in_kind_donations d
       LEFT JOIN users u ON u.id = d.claimed_by
       WHERE d.donor_id = $1
       ORDER BY d.created_at DESC`,
            [req.user.id]
        );
        res.success(result.rows);
    } catch (e) {
        next(e);
    }
});

// GET /api/in-kind/my/:id/requests
router.get('/my/:id/requests', auth('donor'), async (req, res, next) => {
    try {
        const donation = await db.query(
            `SELECT id FROM in_kind_donations WHERE id = $1 AND donor_id = $2`,
            [req.params.id, req.user.id]
        );
        if (!donation.rows[0]) return res.fail('Donation not found', 404);

        const result = await db.query(
            `SELECT r.*,
              u.name                AS beneficiary_name,
              u.email               AS beneficiary_email,
              u.phone               AS beneficiary_phone,
              r.shared_phone        AS beneficiary_shared_phone,
              r.shared_email        AS beneficiary_shared_email
       FROM in_kind_requests r
       JOIN users u ON u.id = r.beneficiary_id
       WHERE r.donation_id = $1
       ORDER BY r.created_at ASC`,
            [req.params.id]
        );
        res.success(result.rows);
    } catch (e) {
        next(e);
    }
});

// POST /api/in-kind/my/:donationId/requests/:requestId/approve
router.post(
    '/my/:donationId/requests/:requestId/approve',
    auth('donor'),
    async (req, res, next) => {
        const client = await db.connect();
        try {
            await client.query('BEGIN');

            const donationRes = await client.query(
                `SELECT d.*, u.name AS donor_name, u.email AS donor_email, u.phone AS donor_phone
         FROM in_kind_donations d
         JOIN users u ON u.id = d.donor_id
         WHERE d.id = $1 AND d.donor_id = $2 AND d.status = 'available'
         FOR UPDATE`,
                [req.params.donationId, req.user.id]
            );
            if (!donationRes.rows[0])
                throw Object.assign(new Error('Donation not found or already claimed'), { status: 404 });

            const donation = donationRes.rows[0];

            const requestRes = await client.query(
                `SELECT r.*, u.id AS beneficiary_user_id
         FROM in_kind_requests r
         JOIN users u ON u.id = r.beneficiary_id
         WHERE r.id = $1 AND r.donation_id = $2 AND r.status = 'pending'`,
                [req.params.requestId, req.params.donationId]
            );
            if (!requestRes.rows[0])
                throw Object.assign(new Error('Request not found or already processed'), { status: 404 });

            const approvedRequest = requestRes.rows[0];

            const shareEmail = req.body.share_email === true;
            const sharePhone = req.body.share_phone === true;
            const donorSharedEmail = shareEmail ? (req.body.donor_email ?? null) : null;
            const donorSharedPhone = sharePhone ? (req.body.donor_phone ?? null) : null;

            await client.query(
                `UPDATE in_kind_requests SET status = 'approved' WHERE id = $1`,
                [req.params.requestId]
            );

            await client.query(
                `UPDATE in_kind_requests
         SET status = 'rejected'
         WHERE donation_id = $1 AND id != $2 AND status = 'pending'`,
                [req.params.donationId, req.params.requestId]
            );

            await client.query(
                `UPDATE in_kind_donations
         SET status = 'claimed',
             claimed_by = $1,
             donor_shared_email = $2,
             donor_shared_phone = $3
         WHERE id = $4`,
                [approvedRequest.beneficiary_user_id, donorSharedEmail, donorSharedPhone, req.params.donationId]
            );

            await client.query('COMMIT');

            // ── AUDIT LOG ──────────────────────────────────────────────────────
            await logAction({
                adminId: req.user.id,
                action: 'APPROVE_IN_KIND_REQUEST',
                targetType: 'in_kind',
                targetId: parseInt(req.params.donationId),
                oldValue: { status: 'available' },
                newValue: {
                    status: 'claimed',
                    request_id: parseInt(req.params.requestId),
                    claimed_by: approvedRequest.beneficiary_user_id,
                },
                reason: null,
                req,
            });
            // ──────────────────────────────────────────────────────────────────

            const contactLine = [
                donorSharedEmail ? `📧 ${donorSharedEmail}` : null,
                donorSharedPhone ? `📞 ${donorSharedPhone}` : null,
            ].filter(Boolean).join(' | ');

            await createNotification(
                approvedRequest.beneficiary_user_id,
                'Your request was approved!',
                `Great news! Your request for "${donation.title}" was approved. ` +
                `Donor: ${donation.donor_name}` +
                (contactLine ? ` — ${contactLine}` : ''),
                'in_kind_approved',
                {
                    donation_id: donation.id,
                    donor_name: donation.donor_name,
                    donor_email: donorSharedEmail,
                    donor_phone: donorSharedPhone,
                }
            );

            const rejectedRes = await db.query(
                `SELECT r.beneficiary_id FROM in_kind_requests r
         WHERE r.donation_id = $1 AND r.status = 'rejected'`,
                [req.params.donationId]
            );

            await Promise.all(
                rejectedRes.rows.map(row =>
                    createNotification(
                        row.beneficiary_id,
                        'Request not selected',
                        `Unfortunately your request for "${donation.title}" was not selected this time.`,
                        'in_kind_rejected',
                        { donation_id: donation.id }
                    )
                )
            );

            res.success({ message: 'Request approved, beneficiaries notified' });
        } catch (e) {
            await client.query('ROLLBACK');
            next(e);
        } finally {
            client.release();
        }
    }
);

// DELETE /api/in-kind/my/:id
router.delete('/my/:id', auth('donor'), async (req, res, next) => {
    const client = await db.connect();
    try {
        await client.query('BEGIN');

        const donation = await client.query(
            `SELECT id, title, status FROM in_kind_donations
       WHERE id = $1 AND donor_id = $2`,
            [req.params.id, req.user.id]
        );
        if (!donation.rows[0]) return res.fail('Donation not found', 404);
        if (donation.rows[0].status === 'claimed')
            return res.fail('Cannot cancel a claimed donation', 400);

        const pending = await client.query(
            `SELECT beneficiary_id FROM in_kind_requests
       WHERE donation_id = $1 AND status = 'pending'`,
            [req.params.id]
        );

        await Promise.all(
            pending.rows.map(row =>
                createNotification(
                    row.beneficiary_id,
                    'Donation cancelled',
                    `The donation "${donation.rows[0].title}" was cancelled by the donor.`,
                    'in_kind_cancelled',
                    { donation_id: donation.rows[0].id }
                )
            )
        );

        await client.query(`DELETE FROM in_kind_requests WHERE donation_id = $1`, [req.params.id]);
        await client.query(
            `DELETE FROM in_kind_donations WHERE id = $1 AND donor_id = $2`,
            [req.params.id, req.user.id]
        );

        // ── AUDIT LOG ──────────────────────────────────────────────────────────
        await logAction({
            adminId: req.user.id,
            action: 'CANCEL_IN_KIND',
            targetType: 'in_kind',
            targetId: parseInt(req.params.id),
            oldValue: { status: donation.rows[0].status, title: donation.rows[0].title },
            newValue: { status: 'cancelled' },
            reason: 'Cancelled by donor',
            req,
        });
        // ──────────────────────────────────────────────────────────────────────

        await client.query('COMMIT');
        res.success({ message: 'Donation cancelled' });
    } catch (e) {
        await client.query('ROLLBACK');
        next(e);
    } finally {
        client.release();
    }
});

// ─── ADMIN ROUTES ─────────────────────────────────────────────────────────────

// GET /api/in-kind/admin/all
router.get('/admin/all', auth('admin'), async (req, res, next) => {
    try {
        const result = await db.query(
            `SELECT d.*,
              donor.name   AS donor_name,
              donor.email  AS donor_email,
              donor.phone  AS donor_phone,
              claimer.name  AS claimed_by_name,
              claimer.email AS claimed_by_email,
              (SELECT COUNT(*) FROM in_kind_requests r
               WHERE r.donation_id = d.id) AS total_requests
       FROM in_kind_donations d
       JOIN users donor ON donor.id = d.donor_id
       LEFT JOIN users claimer ON claimer.id = d.claimed_by
       ORDER BY d.created_at DESC
       LIMIT 200`
        );
        res.success(result.rows);
    } catch (e) {
        next(e);
    }
});

// PATCH /api/in-kind/:id/status
router.patch('/:id/status', auth('admin'), async (req, res, next) => {
    const { status } = req.body;
    const allowed = ['available', 'claimed'];
    if (!allowed.includes(status)) return res.fail('Invalid status', 400);
    try {
        // fetch old status for audit
        const old = await db.query(
            `SELECT status, title FROM in_kind_donations WHERE id = $1`,
            [req.params.id]
        );
        if (!old.rows[0]) return res.fail('Donation not found', 404);

        await db.query(
            `UPDATE in_kind_donations SET status = $1 WHERE id = $2`,
            [status, req.params.id]
        );

        // ── AUDIT LOG ──────────────────────────────────────────────────────────
        await logAction({
            adminId: req.user.id,
            action: 'UPDATE_IN_KIND_STATUS',
            targetType: 'in_kind',
            targetId: parseInt(req.params.id),
            oldValue: { status: old.rows[0].status },
            newValue: { status },
            reason: null,
            req,
        });
        // ──────────────────────────────────────────────────────────────────────

        res.success({ message: 'Status updated' });
    } catch (e) { next(e); }
});

// ─── BENEFICIARY ROUTES ───────────────────────────────────────────────────────

// GET /api/in-kind/my-requests
router.get('/my-requests', auth('beneficiary'), async (req, res, next) => {
    try {
        const result = await db.query(
            `SELECT
                r.id                      AS request_id,
                r.status                  AS request_status,
                r.message                 AS request_message,
                r.created_at              AS requested_at,
                d.id                      AS donation_id,
                d.title                   AS donation_title,
                d.description             AS donation_description,
                d.image_url               AS donation_image_url,
                d.location                AS donation_location,
                d.status                  AS donation_status,
                u.name                    AS donor_name,
                d.donor_shared_email      AS donor_email,
                d.donor_shared_phone      AS donor_phone
             FROM in_kind_requests r
             JOIN in_kind_donations d ON d.id = r.donation_id
             JOIN users u             ON u.id = d.donor_id
             WHERE r.beneficiary_id = $1
             ORDER BY r.created_at DESC`,
            [req.user.id]
        );
        res.success(result.rows);
    } catch (e) {
        next(e);
    }
});

// GET /api/in-kind
router.get('/', auth('beneficiary'), async (req, res, next) => {
    try {
        const result = await db.query(
            `SELECT d.*,
              u.name AS donor_name
       FROM in_kind_donations d
       JOIN users u ON u.id = d.donor_id
       WHERE d.status = 'available'
         AND (d.expires_at IS NULL OR d.expires_at > NOW())
       ORDER BY d.created_at DESC
       LIMIT 100`
        );
        res.success(result.rows);
    } catch (e) {
        next(e);
    }
});

// GET /api/in-kind/:id  ← MUST BE LAST
router.get('/:id', auth('beneficiary'), async (req, res, next) => {
    try {
        const result = await db.query(
            `SELECT d.*,
              u.name AS donor_name,
              (SELECT COUNT(*) FROM in_kind_requests r
               WHERE r.donation_id = d.id) AS total_requests,
              (SELECT json_build_object('id', r.id, 'status', r.status, 'message', r.message)
               FROM in_kind_requests r
               WHERE r.donation_id = d.id AND r.beneficiary_id = $2
               LIMIT 1) AS my_request
       FROM in_kind_donations d
       JOIN users u ON u.id = d.donor_id
       WHERE d.id = $1`,
            [req.params.id, req.user.id]
        );
        if (!result.rows[0]) return res.fail('Donation not found', 404);
        res.success(result.rows[0]);
    } catch (e) {
        next(e);
    }
});

// POST /api/in-kind/:id/request
router.post('/:id/request', auth('beneficiary'), async (req, res, next) => {
    const { error, value } = requestSchema.validate(req.body);
    if (error) return res.fail(error.details[0].message, 400);

    try {
        const donation = await db.query(
            `SELECT d.*, u.id AS donor_user_id
       FROM in_kind_donations d
       JOIN users u ON u.id = d.donor_id
       WHERE d.id = $1 AND d.status = 'available'
         AND (d.expires_at IS NULL OR d.expires_at > NOW())`,
            [req.params.id]
        );
        if (!donation.rows[0]) return res.fail('Donation not available', 404);

        const existing = await db.query(
            `SELECT id FROM in_kind_requests
       WHERE donation_id = $1 AND beneficiary_id = $2`,
            [req.params.id, req.user.id]
        );
        if (existing.rows[0]) return res.fail('You have already requested this item', 409);

        const sharedPhone = value.share_phone ? (value.shared_phone ?? null) : null;
        const sharedEmail = value.share_email ? (value.shared_email ?? null) : null;

        const result = await db.query(
            `INSERT INTO in_kind_requests
               (donation_id, beneficiary_id, message, status, shared_phone, shared_email)
             VALUES ($1, $2, $3, 'pending', $4, $5)
             RETURNING *`,
            [req.params.id, req.user.id, value.message || null, sharedPhone, sharedEmail]
        );

        const beneficiaryRes = await db.query(
            `SELECT name FROM users WHERE id = $1`,
            [req.user.id]
        );
        const beneficiaryName = beneficiaryRes.rows[0]?.name ?? 'Someone';

        await createNotification(
            donation.rows[0].donor_user_id,
            'New request for your donation',
            `${beneficiaryName} has requested your donation: "${donation.rows[0].title}". Open the app to review.`,
            'in_kind_request_received',
            { donation_id: donation.rows[0].id, request_id: result.rows[0].id }
        );

        res.success(result.rows[0], 201);
    } catch (e) {
        next(e);
    }
});

module.exports = router;