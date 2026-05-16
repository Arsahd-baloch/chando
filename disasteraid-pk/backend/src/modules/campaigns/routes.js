const express = require('express');
const router = express.Router();
const db = require('../../config/db');
const auth = require('../../middleware/auth');
const upload = require('../../utils/upload');
const Joi = require('joi');
const cloudinary = require('cloudinary').v2;
const fs = require('fs');
const { logAction } = require('../../utils/audit');

// ─── Validation Schemas ───────────────────────────────────────────────────────

const moneySchema = Joi.object({
  campaign_type: Joi.string().valid('money').required(),
  title: Joi.string().min(5).max(200).required(),
  description: Joi.string().min(20).max(5000).required(),
  category: Joi.string().valid('FOOD', 'MEDICAL', 'SHELTER', 'EDUCATION', 'CLOTHING', 'OTHER').required(),
  target_amount: Joi.number().integer().min(1000).max(10000000).required(),
  location: Joi.string().min(3).max(200).required(),
  end_date: Joi.date().min('now').required(),
  latitude: Joi.number().min(-90).max(90).allow(null, ''),
  longitude: Joi.number().min(-180).max(180).allow(null, ''),
  address: Joi.string().max(500).allow(null, ''),
});

const goodsSchema = Joi.object({
  campaign_type: Joi.string().valid('goods').required(),
  title: Joi.string().min(5).max(200).required(),
  description: Joi.string().min(20).max(5000).required(),
  category: Joi.string().valid('FOOD', 'MEDICAL', 'SHELTER', 'EDUCATION', 'CLOTHING', 'OTHER').required(),
  condition: Joi.string().valid('new_only', 'used_ok').required(),
  location: Joi.string().min(3).max(200).required(),
  end_date: Joi.date().min('now').required(),
  latitude: Joi.number().min(-90).max(90).allow(null, ''),
  longitude: Joi.number().min(-180).max(180).allow(null, ''),
  address: Joi.string().max(500).allow(null, ''),
  // items come as JSON string from multipart form
  items: Joi.string().required(), // will be parsed as JSON array
});

// ─── POST /api/campaigns — Create campaign ────────────────────────────────────
router.post('/', auth('ngo'), upload.single('image'), async (req, res, next) => {
  try {
    const campaign_type = req.body.campaign_type || 'money';

    // Pick the right schema
    const schema = campaign_type === 'goods' ? goodsSchema : moneySchema;
    const { error, value } = schema.validate(req.body, { abortEarly: false });
    if (error) {
      error.isJoi = true;
      return next(error);
    }

    // Verify NGO is approved
    const ngoCheck = await db.query(
      'SELECT id FROM ngo_profiles WHERE user_id=$1 AND status=$2',
      [req.user.id, 'APPROVED']
    );
    if (!ngoCheck.rows[0]) {
      return res.fail('NGO not approved yet', 403);
    }
    const ngo_id = ngoCheck.rows[0].id;

    // Upload image if provided
    let image_url = null;
    if (req.file) {
      image_url = req.file.path; // CloudinaryStorage sets this
    }

    if (campaign_type === 'money') {
      const { title, description, category, target_amount, location, end_date, latitude, longitude, address } = value;

      const result = await db.query(
        `INSERT INTO campaigns
          (ngo_id, title, description, category, target_amount, location, latitude, longitude, address, image_url, end_date, status, campaign_type)
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,'ACTIVE','money')
         RETURNING *`,
        [ngo_id, title, description, category, target_amount, location, latitude || null, longitude || null, address || null, image_url, end_date]
      );

      return res.success(result.rows[0], 201);

    } else {
      // goods campaign
      const { title, description, category, condition, location, end_date, latitude, longitude, address, items: itemsStr } = value;

      // Parse items JSON string
      let items;
      try {
        items = JSON.parse(itemsStr);
      } catch {
        return res.fail('items must be a valid JSON array', 400);
      }

      if (!Array.isArray(items) || items.length === 0) {
        return res.fail('At least one item is required for goods campaign', 400);
      }

      // Validate each item
      for (const item of items) {
        if (!item.item_name || !item.category || !item.quantity_needed) {
          return res.fail('Each item needs item_name, category, and quantity_needed', 400);
        }
        if (!['food', 'medicine', 'clothes', 'other'].includes(item.category)) {
          return res.fail(`Invalid item category: ${item.category}`, 400);
        }
        if (item.quantity_needed < 1) {
          return res.fail('Quantity must be at least 1', 400);
        }
      }

      // Insert campaign (target_amount = 0 for goods)
      const result = await db.query(
        `INSERT INTO campaigns
          (ngo_id, title, description, category, target_amount, location, latitude, longitude, address, image_url, end_date, status, campaign_type, condition)
         VALUES ($1,$2,$3,$4,0,$5,$6,$7,$8,$9,$10,'ACTIVE','goods',$11)
         RETURNING *`,
        [ngo_id, title, description, category, location, latitude || null, longitude || null, address || null, image_url, end_date, condition]
      );

      const campaign = result.rows[0];

      // Insert goods items
      for (const item of items) {
        await db.query(
          `INSERT INTO campaign_goods_items (campaign_id, item_name, category, quantity_needed)
           VALUES ($1,$2,$3,$4)`,
          [campaign.id, item.item_name, item.category, item.quantity_needed]
        );
      }

      // Return campaign with items attached
      campaign.goods_items = items;
      return res.success(campaign, 201);
    }

  } catch (e) { next(e); }
});

// ─── GET /api/campaigns — Browse all campaigns ────────────────────────────────
router.get('/', async (req, res, next) => {
  try {
    const { ngo_id, status, category, campaign_type } = req.query;
    const page = parseInt(req.query.page) || 1;
    const limit = parseInt(req.query.limit) || 10;
    const offset = (page - 1) * limit;

    let query = `
      SELECT
        c.*,
        n.org_name,
        u.email as ngo_email,
        COUNT(d.id) as donor_count
      FROM campaigns c
      JOIN ngo_profiles n ON c.ngo_id = n.id
      JOIN users u ON n.user_id = u.id
      LEFT JOIN donations d ON d.campaign_id = c.id AND d.status = 'VERIFIED'
      WHERE 1=1
    `;
    const params = [];

    if (ngo_id) { params.push(ngo_id); query += ` AND c.ngo_id = $${params.length}`; }
    if (status) { params.push(status); query += ` AND c.status = $${params.length}`; }
    if (category) { params.push(category); query += ` AND c.category = $${params.length}`; }
    if (campaign_type) { params.push(campaign_type); query += ` AND c.campaign_type = $${params.length}`; }

    query += ' GROUP BY c.id, n.id, u.id ORDER BY c.created_at DESC';
    query += ` LIMIT $${params.length + 1} OFFSET $${params.length + 2}`;
    params.push(limit, offset);

    const result = await db.query(query, params);
    res.success(result.rows);
  } catch (e) { next(e); }
});

// ─── GET /api/campaigns/my — NGO's own campaigns ──────────────────────────────
router.get('/my', auth('ngo'), async (req, res, next) => {
  try {
    const ngo = await db.query('SELECT id FROM ngo_profiles WHERE user_id = $1', [req.user.id]);
    if (!ngo.rows[0]) return res.success([]);

    const result = await db.query(`
      SELECT c.*, COUNT(DISTINCT d.user_id) as donor_count
      FROM campaigns c
      LEFT JOIN donations d ON d.campaign_id = c.id AND d.status = 'VERIFIED'
      WHERE c.ngo_id = $1
      GROUP BY c.id
      ORDER BY c.created_at DESC
    `, [ngo.rows[0].id]);

    res.success(result.rows);
  } catch (e) { next(e); }
});

// ─── GET /api/campaigns/map ───────────────────────────────────────────────────
router.get('/map', async (req, res, next) => {
  try {
    const result = await db.query(`
      SELECT c.id, c.title, c.raised_amount, c.target_amount, c.category,
             c.latitude, c.longitude, c.address, c.image_url, c.campaign_type,
             n.org_name
      FROM campaigns c
      JOIN ngo_profiles n ON c.ngo_id = n.id
      WHERE c.status = 'ACTIVE'
        AND c.latitude IS NOT NULL
        AND c.longitude IS NOT NULL
      ORDER BY c.created_at DESC
    `);
    res.success(result.rows);
  } catch (e) { next(e); }
});

// ─── GET /api/campaigns/nearby ────────────────────────────────────────────────
router.get('/nearby', async (req, res, next) => {
  try {
    const { lat, lng, radius = 10 } = req.query;
    if (!lat || !lng) return res.fail('lat and lng required', 400);

    const result = await db.query(`
      SELECT c.id, c.title, c.raised_amount, c.target_amount, c.category,
             c.latitude, c.longitude, c.address, c.image_url, c.campaign_type,
             n.org_name,
             (6371 * acos(
               cos(radians($1)) * cos(radians(c.latitude)) *
               cos(radians(c.longitude) - radians($2)) +
               sin(radians($1)) * sin(radians(c.latitude))
             )) AS distance_km
      FROM campaigns c
      JOIN ngo_profiles n ON c.ngo_id = n.id
      WHERE c.status = 'ACTIVE'
        AND c.latitude IS NOT NULL
        AND c.longitude IS NOT NULL
        AND (6371 * acos(
          cos(radians($1)) * cos(radians(c.latitude)) *
          cos(radians(c.longitude) - radians($2)) +
          sin(radians($1)) * sin(radians(c.latitude))
        )) <= $3
      ORDER BY distance_km ASC
      LIMIT 50
    `, [lat, lng, radius]);

    res.success(result.rows);
  } catch (e) { next(e); }
});

// ─── GET /api/campaigns/:id — Campaign detail (with goods items) ──────────────
router.get('/:id', async (req, res, next) => {
  try {
    const result = await db.query(`
      SELECT
        c.id, c.ngo_id, c.title, c.description, c.category,
        c.target_amount, c.raised_amount, c.image_url, c.location,
        c.latitude, c.longitude, c.address, c.status, c.created_at, c.end_date,
        c.campaign_type, c.condition,
        n.org_name, n.contact_person, n.address as ngo_address, n.mission,
        u.email as ngo_email, u.phone as ngo_phone, u.name as ngo_contact_name,
        COUNT(d.id) as donor_count
      FROM campaigns c
      JOIN ngo_profiles n ON c.ngo_id = n.id
      JOIN users u ON n.user_id = u.id
      LEFT JOIN donations d ON d.campaign_id = c.id AND d.status = 'VERIFIED'
      WHERE c.id = $1
      GROUP BY c.id, n.id, u.id
    `, [req.params.id]);

    if (!result.rows[0]) return res.fail('Campaign not found', 404);

    const campaign = { ...result.rows[0] };

    // If goods campaign, attach items
    if (campaign.campaign_type === 'goods') {
      const itemsResult = await db.query(
        'SELECT * FROM campaign_goods_items WHERE campaign_id = $1 ORDER BY id ASC',
        [campaign.id]
      );
      campaign.goods_items = itemsResult.rows;
    }

    // Add platform bank details for money campaigns
    if (campaign.campaign_type === 'money') {
      campaign.platform_bank_name = process.env.PLATFORM_BANK_NAME;
      campaign.platform_account_title = process.env.PLATFORM_ACCOUNT_TITLE;
      campaign.platform_account_number = process.env.PLATFORM_ACCOUNT_NUMBER;
      campaign.platform_iban = process.env.PLATFORM_IBAN;
    }

    res.success(campaign);
  } catch (e) { next(e); }
});

// ─── PUT /api/campaigns/:id — NGO edits own campaign ─────────────────────────
router.put('/:id', auth('ngo'), upload.single('image'), async (req, res, next) => {
  try {
    const campaign_type = req.body.campaign_type || 'money';
    const schema = campaign_type === 'goods' ? goodsSchema : moneySchema;
    const { error, value } = schema.validate(req.body, { abortEarly: false });
    if (error) { error.isJoi = true; return next(error); }

    const ngo = await db.query('SELECT id FROM ngo_profiles WHERE user_id = $1', [req.user.id]);
    if (!ngo.rows[0]) return res.fail('NGO profile not found', 403);

    let image_url = req.body.image_url;
    if (req.file) image_url = req.file.path;

    const { title, description, category, location, end_date, latitude, longitude, address } = value;

    if (campaign_type === 'money') {
      const { target_amount } = value;
      const result = await db.query(
        `UPDATE campaigns SET title=$1, description=$2, category=$3, target_amount=$4,
          image_url=$5, location=$6, end_date=$7, latitude=$8, longitude=$9, address=$10,
          campaign_type='money', condition=NULL
         WHERE id=$11 AND ngo_id=$12 RETURNING *`,
        [title, description, category, target_amount, image_url, location, end_date, latitude || null, longitude || null, address || null, req.params.id, ngo.rows[0].id]
      );
      if (!result.rows[0]) return res.fail('Campaign not found or not yours', 403);
      return res.success(result.rows[0]);

    } else {
      const { condition, items: itemsStr } = value;
      let items;
      try { items = JSON.parse(itemsStr); } catch { return res.fail('items must be valid JSON', 400); }

      const result = await db.query(
        `UPDATE campaigns SET title=$1, description=$2, category=$3, target_amount=0,
          image_url=$4, location=$5, end_date=$6, latitude=$7, longitude=$8, address=$9,
          campaign_type='goods', condition=$10
         WHERE id=$11 AND ngo_id=$12 RETURNING *`,
        [title, description, category, image_url, location, end_date, latitude || null, longitude || null, address || null, condition, req.params.id, ngo.rows[0].id]
      );
      if (!result.rows[0]) return res.fail('Campaign not found or not yours', 403);

      // Replace goods items
      await db.query('DELETE FROM campaign_goods_items WHERE campaign_id = $1', [req.params.id]);
      for (const item of items) {
        await db.query(
          'INSERT INTO campaign_goods_items (campaign_id, item_name, category, quantity_needed) VALUES ($1,$2,$3,$4)',
          [req.params.id, item.item_name, item.category, item.quantity_needed]
        );
      }

      const campaign = result.rows[0];
      campaign.goods_items = items;
      return res.success(campaign);
    }

  } catch (e) { next(e); }
});

// ✅ DELETE /api/campaigns/:id — logAction ADDED (admin only)
router.delete('/:id', auth('ngo', 'admin'), async (req, res, next) => {
  const client = await db.connect();
  try {
    await client.query('BEGIN');

    if (req.user.role === 'admin') {
      // Fetch before delete so we can log it
      const old = await client.query('SELECT * FROM campaigns WHERE id = $1', [req.params.id]);
      if (!old.rows[0]) { await client.query('ROLLBACK'); return res.fail('Campaign not found', 404); }

      await client.query('DELETE FROM campaigns WHERE id = $1', [req.params.id]);

      await logAction({
        adminId: req.user.id,
        action: 'DELETE_CAMPAIGN',
        targetType: 'campaign',
        targetId: req.params.id,
        oldValue: { title: old.rows[0].title, status: old.rows[0].status, ngo_id: old.rows[0].ngo_id },
        newValue: null,
        req,
      });
    } else {
      // NGO deletes their own — no audit log
      const ngo = await client.query('SELECT id FROM ngo_profiles WHERE user_id = $1', [req.user.id]);
      if (!ngo.rows[0]) { await client.query('ROLLBACK'); return res.fail('NGO profile not found', 403); }

      const result = await client.query(
        'DELETE FROM campaigns WHERE id = $1 AND ngo_id = $2 RETURNING id',
        [req.params.id, ngo.rows[0].id]
      );
      if (!result.rows[0]) { await client.query('ROLLBACK'); return res.fail('Campaign not found or not yours', 403); }
    }

    await client.query('COMMIT');
    res.success({ deleted: true });
  } catch (e) {
    await client.query('ROLLBACK');
    next(e);
  } finally {
    client.release();
  }
});

// ✅ PATCH /api/campaigns/:id/status — logAction ADDED
router.patch('/:id/status', auth('ngo'), async (req, res, next) => {
  const client = await db.connect();
  try {
    const { status } = req.body;
    if (!['ACTIVE', 'PAUSED', 'COMPLETED', 'CANCELLED'].includes(status)) {
      return res.fail('Invalid status', 400);
    }

    await client.query('BEGIN');

    const ngo = await client.query('SELECT id FROM ngo_profiles WHERE user_id = $1', [req.user.id]);
    if (!ngo.rows[0]) { await client.query('ROLLBACK'); return res.fail('NGO profile not found', 403); }

    const old = await client.query(
      'SELECT * FROM campaigns WHERE id = $1 AND ngo_id = $2',
      [req.params.id, ngo.rows[0].id]
    );
    if (!old.rows[0]) { await client.query('ROLLBACK'); return res.fail('Campaign not found or not yours', 403); }

    const result = await client.query(
      'UPDATE campaigns SET status=$1 WHERE id=$2 AND ngo_id=$3 RETURNING *',
      [status, req.params.id, ngo.rows[0].id]
    );

    await logAction({
      adminId: req.user.id,
      action: 'UPDATE_CAMPAIGN_STATUS',
      targetType: 'campaign',
      targetId: req.params.id,
      oldValue: { status: old.rows[0].status },
      newValue: { status },
      req,
    });

    await client.query('COMMIT');
    res.success(result.rows[0]);
  } catch (e) {
    await client.query('ROLLBACK');
    next(e);
  } finally {
    client.release();
  }
});

// ═══════════════════════════════════════════════════════════════════════════════
// GOODS DONATIONS ROUTES
// ═══════════════════════════════════════════════════════════════════════════════

// ─── POST /api/campaigns/:id/goods-donate — Donor submits goods donation ──────
router.post('/:id/goods-donate', auth('donor'), upload.single('image'), async (req, res, next) => {
  try {
    const campaign_id = parseInt(req.params.id);

    // Check campaign exists and is a goods campaign
    const campaignCheck = await db.query(
      `SELECT id, campaign_type, status FROM campaigns WHERE id = $1`,
      [campaign_id]
    );
    if (!campaignCheck.rows[0]) return res.fail('Campaign not found', 404);
    if (campaignCheck.rows[0].campaign_type !== 'goods') return res.fail('This is not a goods campaign', 400);
    if (campaignCheck.rows[0].status !== 'ACTIVE') return res.fail('Campaign is not active', 400);

    const { item_name, description, quantity, location, latitude, longitude, expires_at } = req.body;

    if (!item_name || !quantity || !location) {
      return res.fail('item_name, quantity, and location are required', 400);
    }

    const qty = parseInt(quantity);
    if (isNaN(qty) || qty < 1) return res.fail('Quantity must be at least 1', 400);

    let image_url = null;
    if (req.file) image_url = req.file.path;

    const result = await db.query(
      `INSERT INTO campaign_goods_donations
        (campaign_id, donor_id, item_name, description, quantity, image_url, location, latitude, longitude, expires_at, status)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,'pending')
       RETURNING *`,
      [
        campaign_id,
        req.user.id,
        item_name,
        description || null,
        qty,
        image_url,
        location,
        latitude ? parseFloat(latitude) : null,
        longitude ? parseFloat(longitude) : null,
        expires_at || null,
      ]
    );

    res.success(result.rows[0], 201);
  } catch (e) { next(e); }
});

// ─── GET /api/campaigns/:id/goods-donations — NGO sees all donor responses ────
router.get('/:id/goods-donations', auth('ngo'), async (req, res, next) => {
  try {
    const ngo = await db.query('SELECT id FROM ngo_profiles WHERE user_id = $1', [req.user.id]);
    if (!ngo.rows[0]) return res.fail('NGO profile not found', 403);

    // Verify campaign belongs to this NGO
    const campaignCheck = await db.query(
      'SELECT id FROM campaigns WHERE id = $1 AND ngo_id = $2',
      [req.params.id, ngo.rows[0].id]
    );
    if (!campaignCheck.rows[0]) return res.fail('Campaign not found or not yours', 403);

    const result = await db.query(`
      SELECT
        cgd.*,
        u.name as donor_name,
        u.email as donor_email,
        u.phone as donor_phone
      FROM campaign_goods_donations cgd
      JOIN users u ON cgd.donor_id = u.id
      WHERE cgd.campaign_id = $1
      ORDER BY cgd.created_at DESC
    `, [req.params.id]);

    res.success(result.rows);
  } catch (e) { next(e); }
});

// ─── PATCH /api/campaigns/:id/goods-donations/:donationId — NGO marks received/rejected
router.patch('/:id/goods-donations/:donationId', auth('ngo'), async (req, res, next) => {
  try {
    const { status } = req.body;
    if (!['received', 'rejected'].includes(status)) {
      return res.fail('Status must be received or rejected', 400);
    }

    const ngo = await db.query('SELECT id FROM ngo_profiles WHERE user_id = $1', [req.user.id]);
    if (!ngo.rows[0]) return res.fail('NGO profile not found', 403);

    // Verify campaign belongs to NGO
    const campaignCheck = await db.query(
      'SELECT id FROM campaigns WHERE id = $1 AND ngo_id = $2',
      [req.params.id, ngo.rows[0].id]
    );
    if (!campaignCheck.rows[0]) return res.fail('Campaign not found or not yours', 403);

    const result = await db.query(
      `UPDATE campaign_goods_donations SET status = $1
       WHERE id = $2 AND campaign_id = $3
       RETURNING *`,
      [status, req.params.donationId, req.params.id]
    );

    if (!result.rows[0]) return res.fail('Donation not found', 404);
    res.success(result.rows[0]);
  } catch (e) { next(e); }
});

// ─── GET /api/campaigns/:id/goods-donations/my — Donor sees their own submissions
router.get('/:id/goods-donations/my', auth('donor'), async (req, res, next) => {
  try {
    const result = await db.query(
      `SELECT * FROM campaign_goods_donations
       WHERE campaign_id = $1 AND donor_id = $2
       ORDER BY created_at DESC`,
      [req.params.id, req.user.id]
    );
    res.success(result.rows);
  } catch (e) { next(e); }
});

module.exports = router;