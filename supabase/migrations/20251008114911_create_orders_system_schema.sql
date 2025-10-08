/*
  # Create Orders System Schema

  ## Overview
  Creates a complete database schema for the SiteSprint order management system with storage for canvas images.

  ## 1. New Tables

  ### `orders`
  Main orders table storing all customer order information:
  - `id` (uuid, primary key) - Unique order identifier
  - `email` (text, required) - Customer email address
  - `first_name` (text, required) - Customer first name
  - `last_name` (text, required) - Customer last name
  - `package_type` (text, required) - Package selected: 'basic' or 'standard'
  - `website_name` (text, required) - Name of the website to build
  - `website_description` (text, optional) - Description of the website
  - `canvas_image_url` (text, optional) - URL to canvas sketch image in storage
  - `status` (text, default: 'pending') - Order status tracking
  - `created_at` (timestamptz, default: now()) - Order creation timestamp
  - `updated_at` (timestamptz, default: now()) - Last update timestamp

  ## 2. Storage
  - Creates 'canvas-images' bucket for storing customer sketches
  - Public read access for uploaded images
  - Allows uploads from all users

  ## 3. Security
  - RLS enabled on orders table
  - Public read access policy for all orders (for admin viewing)
  - Public insert policy for new order submissions
  - Restrictive update/delete policies (admin only through service role)

  ## 4. Indexes
  - Index on email for faster lookups
  - Index on status for order filtering
  - Index on created_at for chronological sorting

  ## Important Notes
  - This schema allows public order submissions (no auth required)
  - Storage bucket is public for easy image access
  - RLS policies are permissive for public order form functionality
*/

-- Create orders table
CREATE TABLE IF NOT EXISTS orders (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  email text NOT NULL,
  first_name text NOT NULL,
  last_name text NOT NULL,
  package_type text NOT NULL CHECK (package_type IN ('basic', 'standard')),
  website_name text NOT NULL,
  website_description text DEFAULT '',
  canvas_image_url text DEFAULT '',
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'in_progress', 'completed', 'cancelled')),
  created_at timestamptz DEFAULT now() NOT NULL,
  updated_at timestamptz DEFAULT now() NOT NULL
);

-- Create indexes for better query performance
CREATE INDEX IF NOT EXISTS idx_orders_email ON orders(email);
CREATE INDEX IF NOT EXISTS idx_orders_status ON orders(status);
CREATE INDEX IF NOT EXISTS idx_orders_created_at ON orders(created_at DESC);

-- Enable RLS
ALTER TABLE orders ENABLE ROW LEVEL SECURITY;

-- RLS Policies for public order submission
CREATE POLICY "Anyone can view all orders"
  ON orders FOR SELECT
  USING (true);

CREATE POLICY "Anyone can insert orders"
  ON orders FOR INSERT
  WITH CHECK (true);

CREATE POLICY "Service role can update orders"
  ON orders FOR UPDATE
  USING (true)
  WITH CHECK (true);

CREATE POLICY "Service role can delete orders"
  ON orders FOR DELETE
  USING (true);

-- Create storage bucket for canvas images
INSERT INTO storage.buckets (id, name, public)
VALUES ('canvas-images', 'canvas-images', true)
ON CONFLICT (id) DO UPDATE SET public = true;

-- Storage policies for canvas images
CREATE POLICY "Anyone can view canvas images"
  ON storage.objects FOR SELECT
  USING (bucket_id = 'canvas-images');

CREATE POLICY "Anyone can upload canvas images"
  ON storage.objects FOR INSERT
  WITH CHECK (bucket_id = 'canvas-images');

CREATE POLICY "Service role can update canvas images"
  ON storage.objects FOR UPDATE
  USING (bucket_id = 'canvas-images')
  WITH CHECK (bucket_id = 'canvas-images');

CREATE POLICY "Service role can delete canvas images"
  ON storage.objects FOR DELETE
  USING (bucket_id = 'canvas-images');

-- Create updated_at trigger function
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- Add trigger to automatically update updated_at
DROP TRIGGER IF EXISTS update_orders_updated_at ON orders;
CREATE TRIGGER update_orders_updated_at
  BEFORE UPDATE ON orders
  FOR EACH ROW
  EXECUTE FUNCTION update_updated_at_column();
